-- KCK-379 (Bug, RF_PAG_2, TC_5.2_4): dopo l'ultimo versamento il trigger di
-- conferma di KCK-317 portava partita e prenotazione a Confermata, ma non
-- chiedeva l'accredito al Gestore ne' scriveva le notifiche di conferma.
--
-- Si ridefinisce conferma_partita_dopo_ultimo_versamento() (decisione dei PM
-- su KCK-379). La conferma resta identica; in piu', solo quando la partita
-- passa davvero da Completa a Confermata:
-- 1. nella stessa transazione scrive le notifiche partita_confermata per tutti
--    i Giocatori con Partecipazione confermata e per il Gestore del Campo
--    (D26, C20; UC_PAG_1 passo 8);
-- 2. mette in coda con pg_net la chiamata all'azione disponi_accredito della
--    Edge Function pagamenti (D26: l'accredito segue la conferma), con URL e
--    chiave service role letti dal Vault come il job di KCK-361.
--
-- La coda di pg_net e' una tabella: la richiesta parte solo se la transazione
-- del webhook va in commit, quindi la Edge Function trova sempre la partita
-- gia' Confermata. Qualsiasi errore della messa in coda (segreti mancanti
-- compresi) diventa un WARNING e non fa mai fallire la transazione del
-- webhook; ne' l'URL ne' la chiave compaiono nei messaggi. Per questo
-- db reset e test db non hanno bisogno di segreti.
--
-- Fuori dal Bug (secondo blocco): retry con pg_cron, completamento
-- dell'accredito al collegamento del Gestore (D3), notifiche push FCM.
-- Il trigger quota_conferma_partita_dopo_versamento non cambia.

CREATE OR REPLACE FUNCTION public.conferma_partita_dopo_ultimo_versamento()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    id_partita uuid;
    stato_partita text;
    stato_prenotazione text;
    id_prenotazione uuid;
    id_campo uuid;
    partite_confermate integer;
    url_funzioni text;
    chiave_servizio text;
BEGIN
    SELECT partecipazione.partita_id
      INTO id_partita
      FROM public.partecipazione AS partecipazione
     WHERE partecipazione.id = NEW.partecipazione_id;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    -- Serializza i controlli delle Quote della stessa partita, cosi' due
    -- pagamenti concorrenti non possono entrambi osservare l'altro come aperto.
    PERFORM 1
      FROM public.partita AS partita
     WHERE partita.id = id_partita
     FOR UPDATE;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    IF EXISTS (
        SELECT 1
          FROM public.quota AS quota
          JOIN public.partecipazione AS partecipazione
            ON partecipazione.id = quota.partecipazione_id
         WHERE partecipazione.partita_id = id_partita
           AND quota.stato_versamento <> 'versata'
    ) THEN
        RETURN NEW;
    END IF;

    SELECT partita.stato
      INTO stato_partita
      FROM public.partita AS partita
     WHERE partita.id = id_partita;

    IF stato_partita <> 'Completa' THEN
        RETURN NEW;
    END IF;

    -- Rispetto a KCK-317 si leggono anche id e campo della prenotazione, che
    -- servono alla notifica del Gestore e alla richiesta dell'accredito.
    SELECT prenotazione.stato_blocco, prenotazione.id, prenotazione.campo_id
      INTO stato_prenotazione, id_prenotazione, id_campo
      FROM public.prenotazione AS prenotazione
     WHERE prenotazione.partita_id = id_partita
     FOR UPDATE;

    IF NOT FOUND OR stato_prenotazione NOT IN ('bloccato', 'confermato') THEN
        RETURN NEW;
    END IF;

    UPDATE public.prenotazione
       SET stato_blocco = 'confermato',
           scadenza_blocco = NULL
     WHERE partita_id = id_partita
       AND stato_blocco = 'bloccato';

    UPDATE public.partita
       SET stato = 'Confermata'
     WHERE id = id_partita
       AND stato = 'Completa';

    -- Notifiche e accredito solo se questa transazione ha confermato la
    -- partita: una seconda esecuzione non crea doppioni ne' nuove richieste.
    GET DIAGNOSTICS partite_confermate = ROW_COUNT;
    IF partite_confermate <> 1 THEN
        RETURN NEW;
    END IF;

    -- D26 (C20): notifica a tutti i Giocatori con Partecipazione confermata e
    -- al Gestore del Campo. Sta nella stessa transazione della conferma.
    INSERT INTO public.notifica (account_id, tipo, messaggio)
    SELECT destinatari.account_id,
           'partita_confermata',
           'La partita è confermata.'
      FROM (
          SELECT partecipazione.giocatore_id AS account_id
            FROM public.partecipazione AS partecipazione
           WHERE partecipazione.partita_id = id_partita
             AND partecipazione.risposta_stato = 'confermata'
          UNION
          SELECT campo.gestore_campo_id
            FROM public.campo AS campo
           WHERE campo.id = id_campo
      ) AS destinatari;

    -- D26: richiesta dell'accredito a GestioneTransazioniControl (Edge
    -- Function pagamenti, azione disponi_accredito). Il blocco con EXCEPTION
    -- isola la messa in coda in una sottotransazione: qualsiasi errore
    -- diventa un WARNING e la conferma resta valida.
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
            RAISE WARNING 'accredito non messo in coda per la prenotazione %: segreti kickly_url_funzioni o kickly_chiave_service_role mancanti nel Vault',
                id_prenotazione;
            RETURN NEW;
        END IF;

        -- Timeout esplicito come nel job di KCK-361: comprende la chiamata a
        -- Stripe per il transfer.
        PERFORM net.http_post(
            url := url_funzioni || '/pagamenti',
            body := pg_catalog.jsonb_build_object(
                'azione', 'disponi_accredito',
                'prenotazione_id', id_prenotazione
            ),
            headers := pg_catalog.jsonb_build_object(
                'Content-Type', 'application/json',
                'Authorization', 'Bearer ' || chiave_servizio
            ),
            timeout_milliseconds := 60000
        );
    EXCEPTION
        WHEN OTHERS THEN
            -- Solo il codice SQLSTATE: il testo dell'errore di pg_net
            -- potrebbe riportare l'URL, e nessun segreto va nei messaggi.
            RAISE WARNING 'accredito non messo in coda per la prenotazione % (SQLSTATE %)',
                id_prenotazione, SQLSTATE;
    END;

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.conferma_partita_dopo_ultimo_versamento() IS
    'D26: dopo il versamento dell''ultima Quota, conferma lo slot attivo e la Partita; KCK-379: notifica partita_confermata a Giocatori confermati e Gestore (C20) e mette in coda con pg_net disponi_accredito, senza mai far fallire la transazione.';

REVOKE ALL ON FUNCTION public.conferma_partita_dopo_ultimo_versamento()
    FROM PUBLIC, anon, authenticated;
