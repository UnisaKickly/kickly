-- KCK-401: una Partita puo' prenotare solo un Campo del formato esatto scelto.
-- Il controllo nella RPC evita l'INSERT della Partita non valida; il trigger
-- protegge anche gli INSERT diretti di Prenotazione consentiti dalle policy RLS.

CREATE OR REPLACE FUNCTION public.verifica_tipologia_campo_prenotazione()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Gli aggiornamenti di stato su prenotazioni storiche non cambiano
    -- l'associazione Campo-Partita e restano possibili anche per i campi legacy.
    IF TG_OP = 'UPDATE' THEN
        IF NEW.partita_id = OLD.partita_id AND NEW.campo_id = OLD.campo_id THEN
            RETURN NEW;
        END IF;
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM public.partita AS partita
        JOIN public.campo AS campo
          ON campo.id = NEW.campo_id
        WHERE partita.id = NEW.partita_id
          AND campo.tipologia = partita.tipologia
    ) THEN
        RAISE EXCEPTION
            'La tipologia del campo deve coincidere con quella della partita.'
            USING
                ERRCODE = '23514',
                CONSTRAINT = 'prenotazione_campo_tipologia_check';
    END IF;

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.verifica_tipologia_campo_prenotazione() IS
    'KCK-401: SECURITY DEFINER verifica le tipologie anche quando la RLS non rende visibile la Partita all''utente chiamante; gli aggiornamenti di altri attributi mantengono utilizzabili le prenotazioni legacy.';

DROP TRIGGER IF EXISTS prenotazione_tipologia_campo_coerente
    ON public.prenotazione;

CREATE TRIGGER prenotazione_tipologia_campo_coerente
BEFORE INSERT OR UPDATE ON public.prenotazione
FOR EACH ROW
EXECUTE FUNCTION public.verifica_tipologia_campo_prenotazione();

REVOKE ALL ON FUNCTION public.verifica_tipologia_campo_prenotazione()
    FROM PUBLIC, anon, authenticated;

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
    IF NOT EXISTS (
        SELECT 1
        FROM public.campo
        WHERE id = p_campo_id
          AND tipologia = p_tipologia
    ) THEN
        RAISE EXCEPTION
            'La tipologia del campo deve coincidere con quella della partita.'
            USING
                ERRCODE = '23514',
                CONSTRAINT = 'prenotazione_campo_tipologia_check';
    END IF;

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
    'Crea in un''unica transazione la partita e la prenotazione del suo slot; rifiuta i campi senza tipologia o con tipologia diversa da quella della partita (KCK-401). SECURITY INVOKER, valgono le policy RLS.';

REVOKE ALL ON FUNCTION public.crea_partita(uuid, uuid, timestamptz, text, text, integer, uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.crea_partita(uuid, uuid, timestamptz, text, text, integer, uuid, text) TO authenticated;
