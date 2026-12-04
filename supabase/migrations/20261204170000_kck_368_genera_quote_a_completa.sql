-- KCK-368 (Bug A): generazione delle Quota quando la Partita passa a Completa.
-- Decisioni C9, C13 e D25 (docs/modelli/DECISIONI_RAD.md): per ogni
-- Partecipazione `confermata` senza Quota si crea una Quota `da_versare` con
-- importo = Prenotazione.quota_individuale e termine_versamento = 24 ore prima
-- di Partita.data_ora (2 ore prima se alla transizione ne mancano gia' meno di 24).
--
-- Si usa un trigger sulla tabella Partita, e non codice dentro gestisci_rsvp,
-- perche' cosi' ogni percorso che porta la partita a Completa genera le quote
-- nella stessa transazione e il Giocatore non puo' trovare una partita Completa
-- senza Quota. La funzione e' SECURITY DEFINER (come in KCK-317 e KCK-361): il
-- client non ha INSERT sulla tabella Quota (RLS C) e non deve averlo.

CREATE FUNCTION public.genera_quote_partita_completa()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    v_quota_individuale numeric(10, 2);
    v_termine timestamptz;
BEGIN
    -- Senza Prenotazione non c'e' un importo da addebitare (C11): non si
    -- inventa un valore, la partita resta senza Quota.
    SELECT prenotazione.quota_individuale
      INTO v_quota_individuale
      FROM public.prenotazione AS prenotazione
     WHERE prenotazione.partita_id = NEW.id;

    IF NOT FOUND THEN
        RETURN NEW;
    END IF;

    -- C13: 24 ore prima di data_ora; se mancano gia' meno di 24 ore, 2 ore prima.
    IF NEW.data_ora - interval '24 hours' > pg_catalog.now() THEN
        v_termine := NEW.data_ora - interval '24 hours';
    ELSE
        v_termine := NEW.data_ora - interval '2 hours';
    END IF;

    -- ON CONFLICT rende l'operazione idempotente (Partecipazione 1 - 0..1 Quota,
    -- vincolo UNIQUE su partecipazione_id): una Quota gia' esistente non cambia.
    INSERT INTO public.quota (
        partecipazione_id, importo, stato_versamento, termine_versamento
    )
    SELECT partecipazione.id, v_quota_individuale, 'da_versare', v_termine
      FROM public.partecipazione AS partecipazione
     WHERE partecipazione.partita_id = NEW.id
       AND partecipazione.risposta_stato = 'confermata'
    ON CONFLICT (partecipazione_id) DO NOTHING;

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.genera_quote_partita_completa() IS
    'KCK-368, C9/C13/D25: al passaggio della Partita a Completa crea una Quota da_versare per ogni Partecipazione confermata, con importo = quota_individuale della Prenotazione e termine di versamento di C13.';

REVOKE EXECUTE ON FUNCTION public.genera_quote_partita_completa()
    FROM PUBLIC, anon, authenticated;

CREATE TRIGGER partita_genera_quote_a_completa
    AFTER UPDATE OF stato ON public.partita
    FOR EACH ROW
    WHEN (NEW.stato = 'Completa' AND OLD.stato IS DISTINCT FROM 'Completa')
    EXECUTE FUNCTION public.genera_quote_partita_completa();
