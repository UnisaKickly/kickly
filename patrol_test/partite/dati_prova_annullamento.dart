// Identificativi fittizi delle partite create dallo script SQL di KCK-335.
const String idPartitaTc331 = '33500000-0000-4000-8000-000000000001';
const String idPartitaTc332 = '33500000-0000-4000-8000-000000000002';
const String idPartitaTc333 = '33500000-0000-4000-8000-000000000003';
const String idPartitaTc334 = '33500000-0000-4000-8000-000000000004';
const String idPartitaTc335 = '33500000-0000-4000-8000-000000000005';

// Gli account sono creati sul backend di test; le credenziali arrivano solo
// da dart-define e non vengono salvate nel repository.
const String emailOrganizzatoreTest = String.fromEnvironment(
  'KCK335_ORGANIZZATORE_EMAIL',
);
const String passwordOrganizzatoreTest = String.fromEnvironment(
  'KCK335_ORGANIZZATORE_PASSWORD',
);
const String emailGiocatoreNonOrganizzatoreTest = String.fromEnvironment(
  'KCK335_NON_ORGANIZZATORE_EMAIL',
);
const String passwordGiocatoreNonOrganizzatoreTest = String.fromEnvironment(
  'KCK335_NON_ORGANIZZATORE_PASSWORD',
);
