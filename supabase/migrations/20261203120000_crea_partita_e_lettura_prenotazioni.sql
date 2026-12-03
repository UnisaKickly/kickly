-- crea_partita e lettura della prenotazione di una partita visibile.
--
-- Due lacune emerse provando l'app con Supabase locale (RF_PAR_1, RF_PAR_2):
--
-- 1) crea_partita: SupabasePrenotazioneRepository.creaPartitaConSlot delega a
--    questa funzione l'inserimento atomico di partita e prenotazione (decisione
--    C di KCK-313, D23). Senza la funzione la creazione non puo' completarsi.
--    La funzione e' SECURITY INVOKER: valgono le policy RLS di partita e
--    prenotazione (organizzatore di se' stesso, stato Aperta, blocco
--    'bloccato'), quindi non apre nessuna scorciatoia. Gli importi e la
--    scadenza del blocco li ricalcola il trigger
--    trg_calcola_importi_prenotazione (D25); la partecipazione
--    dell'organizzatore la crea il trigger trg_crea_partecipazione_organizzatore.
--    Uno slot gia' preso fa fallire l'INSERT con il codice 23P01 (vincolo
--    EXCLUDE, D24), che l'app traduce in "slot non disponibile".
--
-- 2) Lettura della prenotazione: la policy prenotazione_select_coinvolti
--    mostrava la prenotazione solo a organizzatore, partecipanti e gestore.
--    Chi apre il dettaglio di una partita pubblica (o di lega) prima di
--    unirsi non la vedeva e il dettaglio falliva ("La partita non e' piu'
--    disponibile"). La nuova policy rende leggibile la prenotazione di ogni
--    partita che l'utente puo' gia' vedere: la sotto-query su partita e'
--    soggetta alla policy partita_select_visibile, quindi la visibilita' non
--    si allarga oltre quella della partita.

CREATE OR REPLACE FUNCTION public.crea_partita(
    p_giocatore_id uuid,
    p_lega_id uuid,
    p_data_ora timestamptz,
    p_tipologia text,
    p_privacy text,
    p_num_partecipanti_richiesti integer,
    p_campo_id uuid,
    p_intervallo text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
DECLARE
    partita_creata public.partita;
    prenotazione_creata public.prenotazione;
BEGIN
    INSERT INTO public.partita (
        giocatore_id,
        lega_id,
        data_ora,
        tipologia,
        privacy,
        num_partecipanti_richiesti,
        stato
    )
    VALUES (
        p_giocatore_id,
        p_lega_id,
        p_data_ora,
        p_tipologia,
        p_privacy,
        p_num_partecipanti_richiesti,
        'Aperta'
    )
    RETURNING * INTO partita_creata;

    -- Importi e scadenza sono segnaposto: li sovrascrive il trigger BEFORE
    -- INSERT calcola_importi_e_scadenza_prenotazione.
    INSERT INTO public.prenotazione (
        partita_id,
        campo_id,
        intervallo,
        stato_blocco,
        costo_concordato,
        quota_individuale,
        commissione,
        netto_gestore
    )
    VALUES (
        partita_creata.id,
        p_campo_id,
        p_intervallo,
        'bloccato',
        0,
        0,
        0,
        0
    )
    RETURNING * INTO prenotazione_creata;

    RETURN pg_catalog.jsonb_build_object(
        'partita', pg_catalog.to_jsonb(partita_creata),
        'prenotazione', pg_catalog.to_jsonb(prenotazione_creata)
    );
END;
$$;

COMMENT ON FUNCTION public.crea_partita(uuid, uuid, timestamptz, text, text, integer, uuid, text) IS
    'Crea in un''unica transazione la partita (Aperta) e la prenotazione bloccata del suo slot (RF_PAR_1); SECURITY INVOKER, valgono le policy RLS.';

REVOKE ALL ON FUNCTION public.crea_partita(uuid, uuid, timestamptz, text, text, integer, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.crea_partita(uuid, uuid, timestamptz, text, text, integer, uuid, text) TO authenticated;

CREATE POLICY prenotazione_select_partita_visibile
    ON public.prenotazione
    FOR SELECT
    TO authenticated
    USING (
        EXISTS (
            SELECT 1
            FROM public.partita
            WHERE partita.id = prenotazione.partita_id
        )
    );

COMMENT ON POLICY prenotazione_select_partita_visibile ON public.prenotazione IS
    'La prenotazione e'' leggibile da chi vede la partita (anche prima di unirsi): serve a DettaglioPartita per costo e quota. La sotto-query su partita e'' filtrata dalla policy partita_select_visibile.';
