-- KCK-361: annullamento della partita alla scadenza del termine di pagamento
-- (D6, D25 C13). RNF_PRE_3 motiva il job: i rimborsi devono partire senza che
-- nessuno apra l'app. Un job pg_cron ogni 5 minuti (frequenza: decisione dei PM
-- su KCK-361) chiama l'azione
-- `annulla_per_scadenza` della Edge Function `pagamenti`, che annulla le
-- partite scadute con la funzione SQL qui sotto e poi rimborsa le quote versate.
--
-- URL e chiave della Edge Function si leggono dal Vault quando il job gira, non
-- quando la migration viene applicata: db reset e test db non hanno bisogno di
-- segreti e nel repository non c'e' nessuna chiave.

CREATE EXTENSION IF NOT EXISTS pg_cron;
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA extensions;

-- Le funzioni di questa migration sono SECURITY DEFINER per lo stesso motivo
-- di conferma_partita_dopo_ultimo_versamento (KCK-317, D26): non dipendono dai
-- privilegi di tabella del chiamante, e l'accesso e' limitato concedendo
-- EXECUTE solo a service_role. Solo invoca_annullamento_per_scadenza ne ha
-- bisogno anche per leggere vault.decrypted_secrets.
CREATE FUNCTION public.annulla_partite_per_scadenza()
RETURNS SETOF uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    id_partita uuid;
BEGIN
    -- Il termine e' della singola Quota (D25 C13), non della partita: basta
    -- una quota da_versare scaduta perche' la partita Completa venga annullata.
    FOR id_partita IN
        SELECT partita.id
          FROM public.partita AS partita
         WHERE partita.stato = 'Completa'
           AND EXISTS (
               SELECT 1
                 FROM public.quota AS quota
                 JOIN public.partecipazione AS partecipazione
                   ON partecipazione.id = quota.partecipazione_id
                WHERE partecipazione.partita_id = partita.id
                  AND quota.stato_versamento = 'da_versare'
                  AND quota.termine_versamento <= pg_catalog.now()
           )
         ORDER BY partita.id
    LOOP
        -- Stesso lock del trigger di conferma (KCK-317): l'ultimo versamento e
        -- l'annullamento della stessa partita non possono incrociarsi.
        PERFORM 1
          FROM public.partita AS partita
         WHERE partita.id = id_partita
           AND partita.stato = 'Completa'
         FOR UPDATE;

        IF NOT FOUND THEN
            CONTINUE;
        END IF;

        -- Ricontrollo dopo il lock: nel frattempo l'ultima quota puo' essere
        -- stata versata.
        IF NOT EXISTS (
            SELECT 1
              FROM public.quota AS quota
              JOIN public.partecipazione AS partecipazione
                ON partecipazione.id = quota.partecipazione_id
             WHERE partecipazione.partita_id = id_partita
               AND quota.stato_versamento = 'da_versare'
               AND quota.termine_versamento <= pg_catalog.now()
        ) THEN
            CONTINUE;
        END IF;

        -- Prima la partita, poi lo slot: e' l'ordine del criterio di
        -- accettazione e della policy RLS di D6. La condizione
        -- stato = 'Completa' rende l'annullamento idempotente.
        UPDATE public.partita
           SET stato = 'Annullata'
         WHERE id = id_partita
           AND stato = 'Completa';

        -- Slot liberato (D6: PrenotazioneControl libera lo slot).
        UPDATE public.prenotazione
           SET stato_blocco = 'liberato',
               scadenza_blocco = NULL
         WHERE partita_id = id_partita
           AND stato_blocco IN ('bloccato', 'confermato');

        RETURN NEXT id_partita;
    END LOOP;

    RETURN;
END;
$$;

COMMENT ON FUNCTION public.annulla_partite_per_scadenza() IS
    'D6, D25 (C13): porta ad Annullata le partite Completa con almeno una Quota da_versare scaduta e libera il loro slot, nella stessa transazione; restituisce gli id delle partite annullate.';

REVOKE EXECUTE ON FUNCTION public.annulla_partite_per_scadenza()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.annulla_partite_per_scadenza()
    TO service_role;

-- Partite Annullata con quote ancora versate da rimborsare (D6, decisione dei
-- PM su KCK-361). Si escludono quelle con un accredito non fallito: il netto
-- e' gia' del Gestore e il RAD non dice come recuperarlo, quindi non si
-- rimborsano e non occupano il limite di ogni giro.
CREATE FUNCTION public.partite_annullate_da_rimborsare(p_limite integer)
RETURNS SETOF uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT partita.id
      FROM public.partita AS partita
     WHERE partita.stato = 'Annullata'
       AND EXISTS (
           SELECT 1
             FROM public.quota AS quota
             JOIN public.partecipazione AS partecipazione
               ON partecipazione.id = quota.partecipazione_id
            WHERE partecipazione.partita_id = partita.id
              AND quota.stato_versamento = 'versata'
       )
       AND NOT EXISTS (
           SELECT 1
             FROM public.prenotazione AS prenotazione
             JOIN public.transazione AS transazione
               ON transazione.prenotazione_id = prenotazione.id
            WHERE prenotazione.partita_id = partita.id
              AND transazione.tipo = 'accredito'
              AND transazione.stato <> 'fallita'
       )
     ORDER BY partita.data_ora DESC
     LIMIT p_limite;
$$;

COMMENT ON FUNCTION public.partite_annullate_da_rimborsare(integer) IS
    'KCK-361 (RF_PAG_3, D6): al piu'' p_limite partite Annullata con quote versate e senza accredito disposto al Gestore, dalla piu'' recente.';

REVOKE EXECUTE ON FUNCTION public.partite_annullate_da_rimborsare(integer)
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.partite_annullate_da_rimborsare(integer)
    TO service_role;

-- Chiamata del job pg_cron. Legge URL delle funzioni e chiave service role dal
-- Vault a ogni giro; se mancano il giro fallisce con un errore che finisce in
-- cron.job_run_details. Ne' l'URL ne' la chiave compaiono nei messaggi.
-- SECURITY DEFINER serve anche a leggere vault.decrypted_secrets.
CREATE FUNCTION public.invoca_annullamento_per_scadenza()
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    url_funzioni text;
    chiave_servizio text;
BEGIN
    SELECT segreto.decrypted_secret
      INTO url_funzioni
      FROM vault.decrypted_secrets AS segreto
     WHERE segreto.name = 'kickly_url_funzioni';

    SELECT segreto.decrypted_secret
      INTO chiave_servizio
      FROM vault.decrypted_secrets AS segreto
     WHERE segreto.name = 'kickly_chiave_service_role';

    IF url_funzioni IS NULL OR url_funzioni = ''
       OR chiave_servizio IS NULL OR chiave_servizio = '' THEN
        RAISE EXCEPTION 'annullamento per scadenza: segreti kickly_url_funzioni o kickly_chiave_service_role mancanti nel Vault';
    END IF;

    -- Timeout esplicito: il default di pg_net (5 s) non basta a un giro con
    -- piu' rimborsi Stripe.
    RETURN net.http_post(
        url := url_funzioni || '/pagamenti',
        body := '{"azione": "annulla_per_scadenza"}'::jsonb,
        headers := pg_catalog.jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || chiave_servizio
        ),
        timeout_milliseconds := 60000
    );
END;
$$;

COMMENT ON FUNCTION public.invoca_annullamento_per_scadenza() IS
    'KCK-361: chiamata del job pg_cron alla Edge Function pagamenti (azione annulla_per_scadenza); URL e chiave dal Vault a ogni giro, mai nei messaggi.';

REVOKE EXECUTE ON FUNCTION public.invoca_annullamento_per_scadenza()
    FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.invoca_annullamento_per_scadenza()
    TO service_role;

-- Ogni 5 minuti (decisione dei PM su KCK-361). Con lo stesso nome cron.schedule aggiorna il job
-- invece di duplicarlo.
SELECT cron.schedule(
    'kickly_annulla_per_scadenza',
    '*/5 * * * *',
    'SELECT public.invoca_annullamento_per_scadenza()'
);
