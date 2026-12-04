-- KCK-366 (RF_PAR_3, D6): lo slot del campo si libera nella stessa transazione
-- che porta la partita ad Annullata.
--
-- Prima di questa migration gestisciAnnullamento() faceva due scritture
-- separate dal client (updateStato(Annullata), poi liberaSlot): se la
-- connessione cadeva tra le due, la partita restava Annullata con la
-- Prenotazione ancora bloccata o confermata, e un nuovo tentativo era
-- rifiutato (PartitaNonAnnullabileException). Ora il passaggio ad Annullata
-- libera la Prenotazione da solo, qualunque ne sia l'origine: l'organizzatore
-- dall'app, oppure il server (annulla_partite_per_scadenza, KCK-361).
--
-- Il codice dell'app non cambia: liberaSlot non fa niente se lo slot e' gia'
-- liberato, e annulla_partite_per_scadenza fa gia' lo stesso UPDATE (resta
-- valido, qui diventa una seconda difesa).

-- SECURITY DEFINER come gli altri trigger del server (KCK-317, KCK-361): il
-- client che annulla non ha il privilegio di aggiornare la prenotazione se non
-- dopo l'annullamento (policy prenotazione_update_organizzatore_libera), e il
-- trigger non deve dipendere dai privilegi di chi esegue l'UPDATE.
CREATE FUNCTION public.libera_slot_partita_annullata()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    -- Stesso valore che scrive liberaSlot: stato liberato e scadenza NULL
    -- (D24). Si toccano solo gli slot ancora attivi, cosi' un secondo giro
    -- non scrive niente.
    UPDATE public.prenotazione
       SET stato_blocco = 'liberato',
           scadenza_blocco = NULL
     WHERE partita_id = NEW.id
       AND stato_blocco IN ('bloccato', 'confermato');

    RETURN NULL;
END;
$$;

COMMENT ON FUNCTION public.libera_slot_partita_annullata() IS
    'D6 (KCK-366): quando partita.stato passa ad Annullata libera la Prenotazione (stato_blocco = liberato, scadenza_blocco NULL) nella stessa transazione.';

-- Non e' una funzione da chiamare: la esegue solo il trigger.
REVOKE EXECUTE ON FUNCTION public.libera_slot_partita_annullata()
    FROM PUBLIC, anon, authenticated;

-- AFTER: la riga ha gia' il nuovo stato e gli altri trigger BEFORE
-- (partita_cambio_stato_consentito) hanno gia' autorizzato il passaggio.
CREATE TRIGGER partita_libera_slot_se_annullata
AFTER UPDATE OF stato ON public.partita
FOR EACH ROW
WHEN (NEW.stato = 'Annullata' AND OLD.stato IS DISTINCT FROM 'Annullata')
EXECUTE FUNCTION public.libera_slot_partita_annullata();
