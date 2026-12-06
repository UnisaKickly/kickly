// Funzioni e dati di supporto comuni ai test di sistema di RF_LEG_2
// (KCK-332, TC_2.2_1...11) eseguiti con Patrol (docs/test/patrol.md).
//
// Non è un test (il nome non finisce in _test.dart): raccoglie le costanti
// della TCS e i passi che i file dei test case ripetono.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart' show SchermataIniziale;
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

// Account fittizi preconfigurati sul backend di test; le credenziali arrivano
// solo da dart-define e non vengono salvate nel repository.
const String emailAdmin = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordAdmin = String.fromEnvironment('KICKLY_TEST_PASSWORD');
const String emailGiocatore = String.fromEnvironment(
  'KICKLY_TEST_MEMBER_EMAIL',
);
const String passwordGiocatore = String.fromEnvironment(
  'KICKLY_TEST_MEMBER_PASSWORD',
);
const String emailGiocatoreNonMembro = String.fromEnvironment(
  'KICKLY_TEST_NON_MEMBER_EMAIL',
);
const String passwordGiocatoreNonMembro = String.fromEnvironment(
  'KICKLY_TEST_NON_MEMBER_PASSWORD',
);
const String nomeGiocatoreNonMembro = String.fromEnvironment(
  'KICKLY_TEST_NON_MEMBER_NAME',
);

// Codici fittizi definiti nella TCS per il formato errato e il codice non valido.
const String codiceNonAlfanumerico = '@@@';
const String codiceInesistente = 'KCK9Z9Z9';
const String linkScadutoTcs = 'https://kickly.app/invite/expired99';
const String linkValidoTcs = 'https://kickly.app/invite/KCK2A2B2';
const String nomeLegaInvitiTcs = 'Amici del Calcetto';
const String nomeLegaPubblicaTcs = 'Torneo Domenica Salerno';

/// Individua il comando che genera un nuovo codice nella gestione inviti.
Finder pulsanteGenerazioneInvito() => find.byWidgetPredicate(
  (Widget widget) =>
      widget is Text &&
      (widget.data?.toLowerCase().contains('genera') ?? false),
);

/// Interrompe il test se mancano le credenziali fittizie dell'account richiesto.
void verificaCredenziali(String email, String password, String ruolo) {
  if (email.isEmpty || password.isEmpty) {
    fail(
      'Credenziali fittizie del $ruolo mancanti: aggiungi al comando Patrol '
      'i dart-define indicati in testa a questo file.',
    );
  }
}

/// Interrompe il test se manca il nome fittizio usato per verificare i membri.
void verificaNomeGiocatoreNonMembro() {
  if (nomeGiocatoreNonMembro.isEmpty) {
    fail(
      'Nome fittizio del Giocatore non membro mancante: aggiungi '
      '--dart-define=KICKLY_TEST_NON_MEMBER_NAME=<nome-giocatore-non-membro>.',
    );
  }
}

/// Crea una lega inviti con nome univoco e la apre come Amministratore.
Future<({String nome, String codice})> preparaLegaInvitiPerAmministratore(
  PatrolIntegrationTester $,
) async {
  await avviaEAccedi($, emailAdmin, passwordAdmin);
  await apriLeghe($);

  // Il nome lega ha al massimo 30 caratteri (GestioneLegaControl.
  // lunghezzaMassimaNome): con il timestamp in millisecondi (13 cifre) si
  // arrivava a 32 e la creazione non andava a buon fine. Il suffisso breve di
  // nomeUnivoco tiene il nome sotto il limite.
  final String nome = nomeUnivoco(nomeLegaInvitiTcs);
  return creaLegaDaSezioneLeghe($, nome);
}

/// Garantisce la pre-condizione TCS di un Giocatore membro non amministratore.
Future<({String nome, String codice})> preparaGiocatoreMembroLegaInviti(
  PatrolIntegrationTester $,
) async {
  final ({String nome, String codice}) lega =
      await preparaLegaInvitiPerAmministratore($);
  await esci($);
  await accedi($, emailGiocatore, passwordGiocatore);
  await aderisciConCodice($, lega.codice);
  await $(DashboardLega).waitUntilVisible();
  await $(lega.nome).waitUntilVisible();
  return lega;
}

/// Apre un link d'invito e ripristina in primo piano l'app dopo l'attesa breve.
Future<void> apriLinkInvito(
  PatrolIntegrationTester $,
  String link,
  Finder schermataAttesa,
) async {
  try {
    await $.platformAutomator.mobile.openUrl(link);
    await $(schermataAttesa)
        .waitUntilVisible(timeout: const Duration(seconds: 3));
  } finally {
    await $.platformAutomator.mobile.openApp();
    await $.pumpAndSettle();
  }
}

/// Avvia l'app reale e autentica l'account indicato dalla pre-condizione TCS.
Future<void> avviaEAccedi(
  PatrolIntegrationTester $,
  String email,
  String password,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
  await accedi($, email, password);
}

/// Apre la sezione Leghe dell'utente autenticato.
Future<void> apriLeghe(PatrolIntegrationTester $) async {
  await $(find.text('Leghe').last).tap();
  await $(const Key('vista_leghe_unisciti')).waitUntilVisible();
}

/// Completa il login usando la schermata iniziale oppure quella di accesso.
Future<void> accedi(
  PatrolIntegrationTester $,
  String email,
  String password,
) async {
  if ($(SchermataIniziale).evaluate().isNotEmpty) {
    await $(SchermataIniziale.chiaveAccedi).tap();
  }
  await $(const Key('form_login_email')).waitUntilVisible();
  await $(const Key('form_login_email')).enterText(email);
  await $(const Key('form_login_password')).enterText(password);
  await $(const Key('form_login_accedi')).tap();
  await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
}

/// Chiude la sessione prima di passare dall'amministratore al Giocatore.
Future<void> esci(PatrolIntegrationTester $) async {
  await $('Profilo').tap();
  await $(const Key('impostazioni_account_esci')).waitUntilVisible();
  await $(const Key('impostazioni_account_esci')).tap();
  await $(SchermataIniziale.chiaveAccedi).waitUntilVisible();
}

/// Apre la sezione Leghe e il modulo UI_LEG_4 per inserire un codice.
Future<void> apriModuloAdesione(PatrolIntegrationTester $) async {
  await $(find.text('Leghe').last).tap();
  await $(const Key('vista_leghe_unisciti')).waitUntilVisible();
  await $(const Key('vista_leghe_unisciti')).tap();
  await $(const Key('form_adesione_lega_codice')).waitUntilVisible();
}

/// Crea una lega privata fittizia e restituisce nome e codice d'invito attivo.
Future<({String nome, String codice})> creaLegaPrivata(
  PatrolIntegrationTester $,
) async {
  final String nome = nomeUnivoco('Invito Calcetto');
  await apriLeghe($);
  return creaLegaDaSezioneLeghe($, nome);
}

/// Crea una lega privata usando il nome fittizio specificato.
Future<({String nome, String codice})> creaLegaDaSezioneLeghe(
  PatrolIntegrationTester $,
  String nome,
) async {
  await $(const Key('vista_leghe_crea')).waitUntilVisible();
  await $(const Key('vista_leghe_crea')).tap();
  await $(const Key('form_lega_nome')).waitUntilVisible();
  await $(const Key('form_lega_nome')).enterText(nome);
  await $(const Key('form_lega_formato_5v5')).tap();
  await $(const Key('form_lega_privacy_privata')).tap();
  await $(const Key('form_lega_invia')).tap();
  await $(DashboardLega).waitUntilVisible();
  await $(nome).waitUntilVisible();

  return (nome: nome, codice: codiceInvitoVisibile($));
}

/// Crea una lega nuova con l'amministratore e autentica il Giocatore non membro.
Future<({String nome, String codice})> preparaInvitoPerMembro(
  PatrolIntegrationTester $,
) async {
  await avviaEAccedi($, emailAdmin, passwordAdmin);
  final ({String nome, String codice}) invito = await creaLegaPrivata($);
  await esci($);
  await accedi($, emailGiocatore, passwordGiocatore);
  return invito;
}

/// Inserisce il codice nel modulo e completa l'adesione alla lega.
Future<void> aderisciConCodice(PatrolIntegrationTester $, String codice) async {
  await apriModuloAdesione($);
  await $(const Key('form_adesione_lega_codice')).enterText(codice);
  await $(const Key('form_adesione_lega_conferma')).tap();
}

/// Estrae dalla dashboard il singolo codice alfanumerico mostrato all'utente.
String codiceInvitoVisibile(PatrolIntegrationTester $) {
  final RegExp formatoCodice = RegExp(r'^[A-HJ-NP-Z2-9]{8}$');
  final Finder codici = find.byWidgetPredicate(
    (Widget widget) =>
        widget is Text &&
        widget.data != null &&
        formatoCodice.hasMatch(widget.data!),
  );
  final Iterable<Text> testi = $.tester.widgetList<Text>(codici);
  expect(testi, hasLength(1));
  return testi.single.data!;
}

/// Distingue le leghe create dai test per evitare collisioni sul backend condiviso.
String nomeUnivoco(String base) {
  final int suffisso = DateTime.now().microsecondsSinceEpoch % 100000000;
  return '$base $suffisso';
}

/// Oracolo comune di TC_2.2_5 e TC_2.2_8: l'avviso «già membro» compare (UI
/// del modulo di adesione) e dice a quale lega l'utente appartiene già, come
/// scrive la TCS («appartiene già alla lega «nome della lega»»). Se il testo non
/// nomina la lega il test fallisce: è un difetto dell'app da segnalare in un
/// Bug, non si cambia l'oracolo.
void verificaAvvisoGiaMembro(PatrolIntegrationTester $, String nomeLega) {
  final Finder avviso = find.textContaining("Sei gia' membro");
  expect(avviso, findsOneWidget);
  final Text testo = $.tester.widget<Text>(avviso);
  expect(
    testo.data,
    contains(nomeLega),
    reason:
        "TCS: l'avviso deve dire che l'utente appartiene già alla lega "
        '«$nomeLega».',
  );
}
