-- Test pgTAP KCK-317: deduplicazione degli eventi Stripe e raccordo server-side D26.
-- Tutte le modifiche avvengono in una transazione annullata.
BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT plan(7);

-- Il registro degli eventi rifiuta una seconda consegna con lo stesso event_id.
INSERT INTO public.eventi_webhook_stripe (event_id, tipo, riferimento_esterno)
VALUES (
    'evt_kck317_test_deduplicazione',
    'checkout.session.completed',
    'cs_test_kck317_deduplicazione'
);

SELECT throws_ok(
    $$INSERT INTO public.eventi_webhook_stripe (event_id, tipo, riferimento_esterno)
      VALUES (
          'evt_kck317_test_deduplicazione',
          'checkout.session.completed',
          'cs_test_kck317_deduplicazione'
      )$$,
    '23505',
    NULL,
    'un event_id Stripe duplicato viene rifiutato'
);

-- Nessuno dei due ruoli client puo' inserire nel registro degli eventi.
SET LOCAL ROLE anon;
SELECT throws_ok(
    $$INSERT INTO public.eventi_webhook_stripe (event_id, tipo)
      VALUES ('evt_kck317_test_anon', 'checkout.session.completed')$$,
    '42501',
    NULL,
    'il ruolo anon non puo'' scrivere nel registro degli eventi'
);
RESET ROLE;

SET LOCAL ROLE authenticated;
SELECT throws_ok(
    $$INSERT INTO public.eventi_webhook_stripe (event_id, tipo)
      VALUES ('evt_kck317_test_authenticated', 'checkout.session.completed')$$,
    '42501',
    NULL,
    'il ruolo authenticated non puo'' scrivere nel registro degli eventi'
);
RESET ROLE;

-- La partita ha due Quote: il primo versamento da solo non conferma lo slot
-- ne' la partita. I riferimenti ai giocatori e al campo usano il seed delle migration.
INSERT INTO public.partita (
    id,
    giocatore_id,
    data_ora,
    tipologia,
    privacy,
    num_partecipanti_richiesti,
    stato
)
VALUES (
    '31700000-0000-4000-8000-000000000301',
    '20200000-0000-4000-8000-000000000001',
    now() + interval '7 days',
    '5v5',
    'pubblica',
    10,
    'Completa'
);

INSERT INTO public.prenotazione (
    id,
    partita_id,
    campo_id,
    intervallo,
    stato_blocco,
    scadenza_blocco,
    costo_concordato,
    quota_individuale,
    commissione,
    netto_gestore
)
VALUES (
    '31700000-0000-4000-8000-000000000401',
    '31700000-0000-4000-8000-000000000301',
    '20200000-0000-4000-8000-000000000202',
    '2040-01-01T20:00/2040-01-01T21:00',
    'bloccato',
    now() + interval '1 day',
    16.00,
    8.00,
    0.00,
    16.00
);

INSERT INTO public.partecipazione (
    id,
    giocatore_id,
    partita_id,
    risposta_stato,
    data_risposta
)
VALUES
    (
        '31700000-0000-4000-8000-000000000501',
        '20200000-0000-4000-8000-000000000002',
        '31700000-0000-4000-8000-000000000301',
        'confermata',
        now()
    ),
    (
        '31700000-0000-4000-8000-000000000502',
        '20200000-0000-4000-8000-000000000003',
        '31700000-0000-4000-8000-000000000301',
        'confermata',
        now()
    );

INSERT INTO public.quota (
    id,
    partecipazione_id,
    importo,
    stato_versamento,
    termine_versamento
)
VALUES
    (
        '31700000-0000-4000-8000-000000000601',
        '31700000-0000-4000-8000-000000000501',
        8.00,
        'da_versare',
        now() + interval '10 days'
    ),
    (
        '31700000-0000-4000-8000-000000000602',
        '31700000-0000-4000-8000-000000000502',
        8.00,
        'da_versare',
        now() + interval '10 days'
    );

UPDATE public.quota
   SET stato_versamento = 'versata'
 WHERE id = '31700000-0000-4000-8000-000000000601';

SELECT is(
    (SELECT stato
       FROM public.partita
      WHERE id = '31700000-0000-4000-8000-000000000301'),
    'Completa',
    'una Quota versata su due non conferma la Partita'
);

SELECT is(
    (SELECT stato_blocco
       FROM public.prenotazione
      WHERE id = '31700000-0000-4000-8000-000000000401'),
    'bloccato',
    'una Quota versata su due non conferma la Prenotazione'
);

UPDATE public.quota
   SET stato_versamento = 'versata'
 WHERE id = '31700000-0000-4000-8000-000000000602';

SELECT is(
    (SELECT stato
       FROM public.partita
      WHERE id = '31700000-0000-4000-8000-000000000301'),
    'Confermata',
    'dopo l''ultima Quota versata la Partita passa a Confermata'
);

SELECT is(
    (SELECT stato_blocco
       FROM public.prenotazione
      WHERE id = '31700000-0000-4000-8000-000000000401'),
    'confermato',
    'dopo l''ultima Quota versata la Prenotazione passa a confermato'
);

SELECT * FROM finish();

ROLLBACK;
