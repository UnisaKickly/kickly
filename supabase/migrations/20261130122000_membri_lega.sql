-- Migration: membri_lega (KCK-276, RF_LEG_3 e RF_LEG_4).
--
-- La card "Membri iscritti" della DashboardLega (mock-up UI_LEG_3) mostra
-- nome e ruolo di ogni membro, ma con le policy di KCK-226 ogni utente legge
-- solo il proprio Account (account_select_own). Questa funzione restituisce ai
-- soli membri della lega i dati minimi della lista (id, nome, cognome e se e'
-- amministratore), in un'unica query: niente email ne' altri dati dell'Account
-- (DG4). Decisione dei PM nel commento 11288 di KCK-228.

-- Restituisce i membri della lega con il loro ruolo.
-- E' SECURITY DEFINER per leggere account oltre la RLS; il filtro
-- e_membro_lega(p_lega_id) fa si' che chi non e' membro riceva un insieme
-- vuoto, come per la policy membro_lega_select_stessa_lega.
CREATE FUNCTION public.membri_lega(p_lega_id uuid)
RETURNS TABLE (
    giocatore_id uuid,
    nome text,
    cognome text,
    amministratore boolean
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT
        membro.giocatore_id,
        account.nome,
        account.cognome,
        EXISTS (
            SELECT 1
            FROM public.amministratore_lega AS amministratore
            WHERE amministratore.lega_id = membro.lega_id
              AND amministratore.giocatore_id = membro.giocatore_id
        ) AS amministratore
    FROM public.membro_lega AS membro
    JOIN public.account AS account
        ON account.id = membro.giocatore_id
    WHERE membro.lega_id = p_lega_id
      AND public.e_membro_lega(p_lega_id)
    ORDER BY account.cognome, account.nome;
$$;

COMMENT ON FUNCTION public.membri_lega(uuid) IS
    'Lista dei membri di una lega con nome, cognome e ruolo, visibile solo ai membri della lega (RF_LEG_3, RF_LEG_4, KCK-276). Nessun altro dato dell''Account.';

REVOKE ALL ON FUNCTION public.membri_lega(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.membri_lega(uuid) TO authenticated;
