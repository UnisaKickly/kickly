-- KCK-317: deduplicazione persistente degli eventi Stripe e conferma server-side
-- di Partita e Prenotazione quando tutte le Quote della partita sono versate.

CREATE TABLE public.eventi_webhook_stripe (
    event_id text NOT NULL,
    tipo text NOT NULL,
    riferimento_esterno text,
    elaborato_il timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT eventi_webhook_stripe_pkey PRIMARY KEY (event_id)
);

COMMENT ON TABLE public.eventi_webhook_stripe IS
    'Registro server-side degli eventi Stripe gia'' elaborati; event_id impedisce la doppia elaborazione (RNF_A_3).';
COMMENT ON COLUMN public.eventi_webhook_stripe.event_id IS
    'Identificativo univoco dell''evento Stripe, usato per deduplicare le consegne.';
COMMENT ON COLUMN public.eventi_webhook_stripe.tipo IS
    'Tipo dell''evento Stripe registrato.';
COMMENT ON COLUMN public.eventi_webhook_stripe.riferimento_esterno IS
    'Identificativo della Checkout Session associata, se disponibile.';
COMMENT ON COLUMN public.eventi_webhook_stripe.elaborato_il IS
    'Istante in cui il server ha registrato l''elaborazione dell''evento.';

-- Nessun ruolo client legge o scrive il registro. La Edge Function usa service_role.
ALTER TABLE public.eventi_webhook_stripe ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.eventi_webhook_stripe FROM PUBLIC, anon, authenticated;
GRANT ALL ON TABLE public.eventi_webhook_stripe TO service_role;

-- La funzione e' SECURITY DEFINER perche' l'aggiornamento arriva dal flusso
-- server-side Pagamenti, senza introdurre una dipendenza Pagamenti -> Partite.
CREATE FUNCTION public.conferma_partita_dopo_ultimo_versamento()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    id_partita uuid;
    stato_partita text;
    stato_prenotazione text;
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

    SELECT prenotazione.stato_blocco
      INTO stato_prenotazione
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

    RETURN NEW;
END;
$$;

COMMENT ON FUNCTION public.conferma_partita_dopo_ultimo_versamento() IS
    'D26: dopo il versamento dell''ultima Quota, conferma lo slot attivo e la Partita, mantenendo il raccordo nel database server-side.';

REVOKE ALL ON FUNCTION public.conferma_partita_dopo_ultimo_versamento()
    FROM PUBLIC, anon, authenticated;

CREATE TRIGGER quota_conferma_partita_dopo_versamento
AFTER UPDATE OF stato_versamento ON public.quota
FOR EACH ROW
WHEN (
    OLD.stato_versamento IS DISTINCT FROM NEW.stato_versamento
    AND NEW.stato_versamento = 'versata'
)
EXECUTE FUNCTION public.conferma_partita_dopo_ultimo_versamento();
