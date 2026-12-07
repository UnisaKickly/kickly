-- KCK-395 (D33): tipologia del Campo, cioè il formato di gioco scelto dal
-- Gestore in UI_GES_3 e mostrato in UI_GES_1 (RF_ACC_1).
-- La colonna è facoltativa: le righe esistenti (seed, test pgTAP, campi già
-- creati) restano NULL, "tipo da definire". L'obbligo in salvataggio lo
-- verifica GestioneCampiControl.salvaCampo (DatiCampoNonValidiException).

ALTER TABLE public.campo
    ADD COLUMN tipologia text;

ALTER TABLE public.campo
    ADD CONSTRAINT campo_tipologia_check
        CHECK (
            tipologia IS NULL
            OR tipologia IN ('5v5', '6v6', '7v7', '8v8', '9v9', '10v10', '11v11')
        );

COMMENT ON COLUMN public.campo.tipologia IS
    'D33: formato di gioco del campo, stessi valori di partita.tipologia e lega.tipologia_match (formato 5v5 ... 11v11; la conversione da 5vs5 la fa il codice Dart). NULL per i campi creati prima di KCK-395.';
COMMENT ON CONSTRAINT campo_tipologia_check ON public.campo IS
    'D33: ammette solo i valori di partita_tipologia_check, senza introdurne di nuovi.';
