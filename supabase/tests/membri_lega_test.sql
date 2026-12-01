-- Test pgTAP della funzione membri_lega (KCK-276).
-- Verifica che solo i membri della lega leggano la lista dei membri con nome,
-- cognome e ruolo, che anon non possa eseguirla e che non esponga altri dati.
BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT plan(8);

-- Crea un utente fittizio: il trigger della migration A crea l'Account, qui
-- si completa l'onboarding come Giocatore.
CREATE FUNCTION pg_temp.crea_giocatore(
    p_id uuid,
    p_email text,
    p_nome text,
    p_cognome text
)
RETURNS void
LANGUAGE sql
AS $$
    INSERT INTO auth.users (
        id,
        instance_id,
        aud,
        role,
        email,
        encrypted_password,
        email_confirmed_at,
        raw_app_meta_data,
        raw_user_meta_data,
        created_at,
        updated_at,
        confirmation_token,
        recovery_token,
        email_change,
        email_change_token_new
    )
    VALUES (
        p_id,
        '00000000-0000-4000-8000-000000000000',
        'authenticated',
        'authenticated',
        p_email,
        extensions.crypt('KicklyTest2026!', extensions.gen_salt('bf')),
        pg_catalog.now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('nome', p_nome, 'cognome', p_cognome, 'eta', '25'),
        pg_catalog.now(),
        pg_catalog.now(),
        '',
        '',
        '',
        ''
    );
    UPDATE public.account
    SET ruolo_account = 'Giocatore',
        stato_onboarding = 'completato'
    WHERE id = p_id;
    INSERT INTO public.giocatore (account_id) VALUES (p_id);
$$;

-- Simula il JWT dell'utente collegato, letto da auth.uid().
CREATE FUNCTION pg_temp.imposta_jwt(p_id uuid, p_ruolo text)
RETURNS void
LANGUAGE sql
AS $$
    SELECT pg_catalog.set_config('request.jwt.claim.sub', coalesce(p_id::text, ''), true);
    SELECT pg_catalog.set_config(
        'request.jwt.claims',
        CASE
            WHEN p_id IS NULL THEN jsonb_build_object('role', p_ruolo)::text
            ELSE jsonb_build_object('sub', p_id, 'role', p_ruolo)::text
        END,
        true
    );
$$;

GRANT EXECUTE ON FUNCTION pg_temp.imposta_jwt(uuid, text) TO PUBLIC;

-- Fixture: un amministratore e un membro della lega, un giocatore esterno.
SELECT pg_temp.crea_giocatore(
    '27600000-0000-4000-8000-000000000001',
    'admin.276@example.test',
    'Marco',
    'Verdi'
);
SELECT pg_temp.crea_giocatore(
    '27600000-0000-4000-8000-000000000002',
    'membro.276@example.test',
    'Anna',
    'Bianchi'
);
SELECT pg_temp.crea_giocatore(
    '27600000-0000-4000-8000-000000000003',
    'esterno.276@example.test',
    'Luca',
    'Neri'
);

CREATE TEMP TABLE lega_276 AS
SELECT id
FROM public.crea_lega(
    'Lega KCK-276',
    '5v5',
    'privata',
    'PGTAP276',
    '2030-12-01T20:00:00+00:00'::timestamptz,
    '27600000-0000-4000-8000-000000000001'::uuid
);

INSERT INTO public.membro_lega (lega_id, giocatore_id)
SELECT id, '27600000-0000-4000-8000-000000000002'::uuid FROM lega_276;

GRANT SELECT ON lega_276 TO PUBLIC;

-- La funzione restituisce solo le quattro colonne della lista.
SELECT is(
    (SELECT array_agg(nome_colonna ORDER BY posizione)
     FROM unnest(
         (SELECT proargnames FROM pg_catalog.pg_proc
          WHERE oid = 'public.membri_lega(uuid)'::regprocedure)
     ) WITH ORDINALITY AS colonne(nome_colonna, posizione)),
    ARRAY['p_lega_id', 'giocatore_id', 'nome', 'cognome', 'amministratore']::text[],
    'membri_lega restituisce solo giocatore_id, nome, cognome e amministratore'
);

SELECT ok(
    (SELECT prosecdef
            AND proconfig @> ARRAY['search_path=""']
     FROM pg_catalog.pg_proc
     WHERE oid = 'public.membri_lega(uuid)'::regprocedure),
    'membri_lega e'' SECURITY DEFINER con search_path vuoto'
);

SELECT ok(
    NOT has_function_privilege('anon', 'public.membri_lega(uuid)', 'EXECUTE')
    AND has_function_privilege('authenticated', 'public.membri_lega(uuid)', 'EXECUTE'),
    'membri_lega e'' eseguibile solo dal ruolo authenticated'
);

-- anon non puo' eseguirla.
SELECT pg_temp.imposta_jwt(NULL, 'anon');
SET LOCAL ROLE anon;

SELECT throws_ok(
    $$SELECT * FROM public.membri_lega('00000000-0000-4000-8000-000000000000')$$,
    '42501',
    NULL,
    'anon non puo'' eseguire membri_lega'
);

RESET ROLE;

-- Un membro ordinario vede tutti i membri con nome, cognome e ruolo.
SELECT pg_temp.imposta_jwt(
    '27600000-0000-4000-8000-000000000002',
    'authenticated'
);
SET LOCAL ROLE authenticated;

SELECT results_eq(
    $$SELECT giocatore_id, nome, cognome, amministratore
      FROM public.membri_lega((SELECT id FROM lega_276))$$,
    $$VALUES
        ('27600000-0000-4000-8000-000000000002'::uuid, 'Anna'::text, 'Bianchi'::text, false),
        ('27600000-0000-4000-8000-000000000001'::uuid, 'Marco'::text, 'Verdi'::text, true)$$,
    'un membro vede la lista dei membri con nome, cognome e ruolo'
);

RESET ROLE;

-- L'amministratore vede la stessa lista.
SELECT pg_temp.imposta_jwt(
    '27600000-0000-4000-8000-000000000001',
    'authenticated'
);
SET LOCAL ROLE authenticated;

SELECT is(
    (SELECT count(*)::integer
     FROM public.membri_lega((SELECT id FROM lega_276))
     WHERE amministratore),
    1,
    'l''amministratore vede se stesso come unico amministratore'
);

RESET ROLE;

-- Un giocatore che non e' membro non riceve nessuna riga.
SELECT pg_temp.imposta_jwt(
    '27600000-0000-4000-8000-000000000003',
    'authenticated'
);
SET LOCAL ROLE authenticated;

SELECT is(
    (SELECT count(*)::integer
     FROM public.membri_lega((SELECT id FROM lega_276))),
    0,
    'un non membro non riceve la lista dei membri'
);

RESET ROLE;

-- Una lega inesistente restituisce un insieme vuoto, senza errori.
SELECT pg_temp.imposta_jwt(
    '27600000-0000-4000-8000-000000000001',
    'authenticated'
);
SET LOCAL ROLE authenticated;

SELECT is(
    (SELECT count(*)::integer
     FROM public.membri_lega('00000000-0000-4000-8000-0000000000ff')),
    0,
    'una lega inesistente restituisce un insieme vuoto'
);

RESET ROLE;

SELECT * FROM finish();

ROLLBACK;
