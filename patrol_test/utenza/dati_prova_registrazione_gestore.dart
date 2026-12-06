// Preparazione e pulizia dell'account fittizio usato dai test di sistema della
// Registrazione Gestore (RF_ACC_1, TC_1.1_4, TC_1.1_7 e TC_1.1_8, KCK-328).
//
// Perche' esiste: la TCS usa sempre la stessa email (arechi.gestione@gmail.com).
// TC_1.1_7 e TC_1.1_8 la creano dall'app e vogliono che NON esista prima;
// TC_1.1_4 vuole che ESISTA gia'. Senza una pulizia ogni test dipenderebbe
// dall'ordine di esecuzione e da un PM che cancella l'utente a mano. Qui il
// test prepara da solo il proprio stato con la service role e lo ripulisce.
//
// Sicurezza: la service role puo' cancellare qualunque utente, quindi si usa
// SOLO sul Supabase locale (verificaConfigurazioneLocaleGestore). I valori
// arrivano da config.json fuori dal repository (docs/test/patrol.md); nel
// repository non c'e' nessuna chiave e tutti i dati sono fittizi.
import 'package:supabase_flutter/supabase_flutter.dart'
    show AdminUserAttributes, AuthClientOptions, SupabaseClient, User;

/// Email dell'account Gestore fittizio indicata nella TCS (TC_1.1_4, 7, 8).
const String emailGestoreProva = 'arechi.gestione@gmail.com';

/// Password fittizia dell'account, la stessa che i test digitano nell'app.
const String passwordGestoreProva = 'Arechi2026';

const String _urlSupabase = String.fromEnvironment('SUPABASE_URL');
const String _chiaveServiceRole = String.fromEnvironment(
  'KICKLY_TEST_SERVICE_ROLE_KEY',
);

/// Rifiuta ogni configurazione non locale prima che la service role possa
/// essere usata: il setup non deve mai toccare il progetto condiviso online.
void verificaConfigurazioneLocaleGestore() {
  if (_urlSupabase.isEmpty || _chiaveServiceRole.isEmpty) {
    throw StateError(
      'Config locale mancante: config.json deve fornire SUPABASE_URL e '
      'KICKLY_TEST_SERVICE_ROLE_KEY del Supabase locale, da passare con '
      '--dart-define-from-file=config.json (vedi docs/test/patrol.md).',
    );
  }

  final Uri? uri = Uri.tryParse(_urlSupabase);
  const Set<String> hostLocali = <String>{'127.0.0.1', 'localhost', '10.0.2.2'};
  if (uri == null || !hostLocali.contains(uri.host) || uri.port != 54321) {
    throw StateError(
      'I test RF_ACC_1 cancellano utenti con la service role: SUPABASE_URL '
      'deve puntare all\'istanza Supabase locale sulla porta 54321.',
    );
  }
}

/// Apre un client di setup con la service role, solo dopo il controllo locale.
SupabaseClient _clientDiSetup() {
  verificaConfigurazioneLocaleGestore();
  return SupabaseClient(
    _urlSupabase,
    _chiaveServiceRole,
    authOptions: const AuthClientOptions(autoRefreshToken: false),
  );
}

/// Cancella l'account di [emailGestoreProva], se esiste. E' idempotente.
///
/// Si elimina l'utente di Supabase Auth: la riga di `account` e quelle che
/// dipendono da lei (`giocatore`, `gestore_campo`, `dispositivo_registrato`)
/// spariscono per cascata (ON DELETE CASCADE nella migration schema_a).
Future<void> eliminaAccountGestore() async {
  final SupabaseClient client = _clientDiSetup();
  try {
    await _eliminaUtenteConEmail(client, emailGestoreProva);
  } finally {
    await client.dispose();
  }
}

/// Garantisce che esista un account con [emailGestoreProva] (pre-condizione
/// di TC_1.1_4), ricreandolo da zero cosi' lo stato e' sempre lo stesso.
///
/// I metadati `nome`, `cognome` ed `eta` servono al trigger che crea la riga
/// di `account`: senza, i vincoli dell'account rifiuterebbero l'inserimento.
Future<void> creaAccountGestore() async {
  final SupabaseClient client = _clientDiSetup();
  try {
    await _eliminaUtenteConEmail(client, emailGestoreProva);
    await client.auth.admin.createUser(
      AdminUserAttributes(
        email: emailGestoreProva,
        password: passwordGestoreProva,
        emailConfirm: true,
        userMetadata: <String, dynamic>{
          'nome': 'Luca',
          'cognome': 'Esposito',
          'eta': 34,
        },
      ),
    );
  } finally {
    await client.dispose();
  }
}

/// Cerca l'utente per email, scorrendo le pagine dell'elenco, e lo cancella.
Future<void> _eliminaUtenteConEmail(SupabaseClient client, String email) async {
  const int perPagina = 200;
  for (int pagina = 1; ; pagina++) {
    final List<User> utenti = await client.auth.admin.listUsers(
      page: pagina,
      perPage: perPagina,
    );
    for (final User utente in utenti) {
      if (utente.email?.toLowerCase() == email.toLowerCase()) {
        await client.auth.admin.deleteUser(utente.id);
        return;
      }
    }
    if (utenti.length < perPagina) return;
  }
}
