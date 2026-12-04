// Test di sistema dell'adesione tramite codice d'invito (RF_LEG_2), eseguiti
// con Patrol sull'app reale e sul backend configurato in config.json.
//
// Comando (dalla radice del repo):
//   patrol test --device emulator-5554 \
//     -t patrol_test/leghe/tc_2_2_1_11_generatore_gestione_inviti_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email-admin> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password-admin> \
//     --dart-define=KICKLY_TEST_MEMBER_EMAIL=<email-giocatore> \
//     --dart-define=KICKLY_TEST_MEMBER_PASSWORD=<password-giocatore> \
//     --dart-define=KICKLY_TEST_NON_MEMBER_EMAIL=<email-giocatore-non-membro> \
//     --dart-define=KICKLY_TEST_NON_MEMBER_PASSWORD=<password-giocatore-non-membro> \
//     --dart-define=KICKLY_TEST_NON_MEMBER_NAME=<nome-giocatore-non-membro>
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

// Registra i test della TCS per il generatore e la gestione degli inviti.
void main() {
  // TC_2.2_1: un Giocatore membro non deve poter condividere l'invito della lega.
  patrolTest('tc_2_2_1_membro_non_amministratore_non_genera_invito', ($) async {
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore membro');
    final ({String nome, String codice}) lega =
        await _preparaGiocatoreMembroLegaInviti($);
    await $(DashboardLega).waitUntilVisible();
    await $(lega.nome).waitUntilVisible();

    final Finder pulsanteCondivisione = $('Condividi link');
    if (pulsanteCondivisione.evaluate().isEmpty) {
      expect(_pulsanteGenerazioneInvito(), findsNothing);
      expect($('Copia codice'), findsNothing);
    } else {
      await $(pulsanteCondivisione).tap();
      await $.pumpAndSettle();

      expect(find.textContaining('amministratore'), findsOneWidget);
      expect(find.text('Link copiato'), findsNothing);
    }
  });

  // TC_2.2_2: l'Amministratore genera un nuovo codice e il relativo link.
  patrolTest('tc_2_2_2_amministratore_genera_invito', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'Amministratore');
    final ({String nome, String codice}) lega =
        await _preparaLegaInvitiPerAmministratore($);
    await $(lega.nome).waitUntilVisible();
    final String codicePrecedente = lega.codice;
    final Finder pulsanteGenerazione = _pulsanteGenerazioneInvito();
    await $(pulsanteGenerazione).waitUntilVisible();
    await $(pulsanteGenerazione).tap();
    await $.pumpAndSettle();
    final String codice = _codiceInvitoVisibile($);

    expect(codice, isNot(codicePrecedente));
    await $('Copia codice').tap();
    await $(find.text('Codice copiato')).waitUntilVisible();
    final ClipboardData? codiceCopiato = await Clipboard.getData('text/plain');
    expect(codiceCopiato?.text, codice);

    await $('Condividi link').tap();
    await $(find.text('Link copiato')).waitUntilVisible();
    final ClipboardData? linkCopiato = await Clipboard.getData('text/plain');
    expect(linkCopiato?.text, startsWith('https://'));
    expect(linkCopiato?.text, contains(codice));
  });

  // TC_2.2_3: un codice non alfanumerico mostra l'errore senza iscrivere l'utente.
  patrolTest('tc_2_2_3_codice_non_alfanumerico_rifiutato', ($) async {
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    await _avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await _apriModuloAdesione($);
    await $(const Key('form_adesione_lega_codice'))
        .enterText(codiceNonAlfanumerico);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(const Key('form_adesione_lega_non_valido')).waitUntilVisible();

    expect($('Codice non valido'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_4: il codice inesistente o scaduto non apre la lega né crea adesioni.
  patrolTest('tc_2_2_4_codice_inesistente_o_scaduto_rifiutato', ($) async {
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    await _avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await _apriModuloAdesione($);
    await $(const Key('form_adesione_lega_codice'))
        .enterText(codiceInesistente);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(const Key('form_adesione_lega_non_valido')).waitUntilVisible();

    expect($('Codice non valido'), findsOneWidget);
    expect(find.textContaining('nessuna lega attiva'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_5: il Giocatore già iscritto non viene aggiunto una seconda volta.
  patrolTest('tc_2_2_5_giocatore_gia_membro_non_duplicato', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'Amministratore');
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    final ({String nome, String codice}) invito = await _preparaInvitoPerMembro(
      $,
    );
    await _aderisciConCodice($, invito.codice);

    await _apriModuloAdesione($);
    await $(const Key('form_adesione_lega_codice')).enterText(invito.codice);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(const Key('form_adesione_lega_codice')).waitUntilVisible();

    expect($("Sei gia' membro di questa lega"), findsOneWidget);
    expect($(invito.nome), findsNothing);
  });

  // TC_2.2_6: il Giocatore non ancora membro entra con un codice valido.
  patrolTest('tc_2_2_6_giocatore_non_membro_aderisce_con_codice', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'Amministratore');
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    final ({String nome, String codice}) invito = await _preparaInvitoPerMembro(
      $,
    );
    await _aderisciConCodice($, invito.codice);

    await $(DashboardLega).waitUntilVisible();
    await $(invito.nome).waitUntilVisible();
    await $(find.text('Ti sei unito alla lega «${invito.nome}»'))
        .waitUntilVisible();

    expect($(invito.nome), findsOneWidget);
  });

  // TC_2.2_7: un link d'invito scaduto deve mostrare UI_LEG_5 senza aprire la lega.
  patrolTest('tc_2_2_7_link_scaduto_rifiutato', ($) async {
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    await _avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await _apriLinkInvito(
      $,
      linkScadutoTcs,
      find.byKey(const Key('form_adesione_lega_non_valido')),
    );

    expect(find.textContaining('non è più'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_8: un membro che apre il link attivo deve ricevere l'avviso di doppia adesione.
  patrolTest('tc_2_2_8_membro_non_si_riunisce_da_link', ($) async {
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore membro');
    await _avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await _apriLinkInvito(
      $,
      linkValidoTcs,
      find.byKey(const Key('form_adesione_lega_conferma')),
    );
    await $(const Key('form_adesione_lega_conferma')).tap();

    expect($("Sei gia' membro di questa lega"), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_9: un non membro che apre il link attivo aderisce alla lega.
  patrolTest('tc_2_2_9_non_membro_aderisce_da_link', ($) async {
    _verificaCredenziali(
      emailGiocatoreNonMembro,
      passwordGiocatoreNonMembro,
      'Giocatore non membro',
    );
    _verificaNomeGiocatoreNonMembro();
    await _avviaEAccedi($, emailGiocatoreNonMembro, passwordGiocatoreNonMembro);
    await _apriLinkInvito(
      $,
      linkValidoTcs,
      find.byKey(const Key('form_adesione_lega_conferma')),
    );
    await $(const Key('form_adesione_lega_conferma')).tap();

    await $(DashboardLega).waitUntilVisible();
    await $(nomeLegaInvitiTcs).waitUntilVisible();
    await $(nomeGiocatoreNonMembro).waitUntilVisible();
  });

  // TC_2.2_10: un Giocatore già iscritto non deve poter aderire di nuovo alla lega pubblica.
  patrolTest('tc_2_2_10_membro_lega_pubblica_non_si_iscrive_due_volte', (
    $,
  ) async {
    _verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore membro');
    await _avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await _apriLeghe($);
    await $(nomeLegaPubblicaTcs).waitUntilVisible();
    await $(nomeLegaPubblicaTcs).tap();
    await $('Unisciti alla lega').waitUntilVisible();
    await $('Unisciti alla lega').tap();

    expect(find.textContaining('membro'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_11: un Giocatore non membro deve potersi unire alla lega pubblica.
  patrolTest('tc_2_2_11_non_membro_aderisce_a_lega_pubblica', ($) async {
    _verificaCredenziali(
      emailGiocatoreNonMembro,
      passwordGiocatoreNonMembro,
      'Giocatore non membro',
    );
    _verificaNomeGiocatoreNonMembro();
    await _avviaEAccedi($, emailGiocatoreNonMembro, passwordGiocatoreNonMembro);
    await _apriLeghe($);
    await $(nomeLegaPubblicaTcs).waitUntilVisible();
    await $(nomeLegaPubblicaTcs).tap();
    await $('Unisciti alla lega').waitUntilVisible();
    await $('Unisciti alla lega').tap();

    await $(DashboardLega).waitUntilVisible();
    await $(nomeLegaPubblicaTcs).waitUntilVisible();
    await $(nomeGiocatoreNonMembro).waitUntilVisible();
  });
}

/// Individua il comando che genera un nuovo codice nella gestione inviti.
Finder _pulsanteGenerazioneInvito() => find.byWidgetPredicate(
  (Widget widget) =>
      widget is Text &&
      (widget.data?.toLowerCase().contains('genera') ?? false),
);

/// Interrompe il test se mancano le credenziali fittizie dell'account richiesto.
void _verificaCredenziali(String email, String password, String ruolo) {
  if (email.isEmpty || password.isEmpty) {
    fail(
      'Credenziali fittizie del $ruolo mancanti: aggiungi al comando Patrol '
      'i dart-define indicati in testa a questo file.',
    );
  }
}

/// Interrompe il test se manca il nome fittizio usato per verificare i membri.
void _verificaNomeGiocatoreNonMembro() {
  if (nomeGiocatoreNonMembro.isEmpty) {
    fail(
      'Nome fittizio del Giocatore non membro mancante: aggiungi '
      '--dart-define=KICKLY_TEST_NON_MEMBER_NAME=<nome-giocatore-non-membro>.',
    );
  }
}

/// Crea una lega inviti con nome univoco e la apre come Amministratore.
Future<({String nome, String codice})> _preparaLegaInvitiPerAmministratore(
  PatrolIntegrationTester $,
) async {
  await _avviaEAccedi($, emailAdmin, passwordAdmin);
  await _apriLeghe($);

  final String nome =
      '$nomeLegaInvitiTcs ${DateTime.now().millisecondsSinceEpoch}';
  return _creaLegaDaSezioneLeghe($, nome);
}

/// Garantisce la pre-condizione TCS di un Giocatore membro non amministratore.
Future<({String nome, String codice})> _preparaGiocatoreMembroLegaInviti(
  PatrolIntegrationTester $,
) async {
  final ({String nome, String codice}) lega =
      await _preparaLegaInvitiPerAmministratore($);
  await _esci($);
  await _accedi($, emailGiocatore, passwordGiocatore);
  await _aderisciConCodice($, lega.codice);
  await $(DashboardLega).waitUntilVisible();
  await $(lega.nome).waitUntilVisible();
  return lega;
}

/// Apre un link d'invito e ripristina in primo piano l'app dopo l'attesa breve.
Future<void> _apriLinkInvito(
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
Future<void> _avviaEAccedi(
  PatrolIntegrationTester $,
  String email,
  String password,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
  await _accedi($, email, password);
}

/// Apre la sezione Leghe dell'utente autenticato.
Future<void> _apriLeghe(PatrolIntegrationTester $) async {
  await $(find.text('Leghe').last).tap();
  await $(const Key('vista_leghe_unisciti')).waitUntilVisible();
}

/// Completa il login usando la schermata iniziale oppure quella di accesso.
Future<void> _accedi(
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
Future<void> _esci(PatrolIntegrationTester $) async {
  await $('Profilo').tap();
  await $(const Key('impostazioni_account_esci')).waitUntilVisible();
  await $(const Key('impostazioni_account_esci')).tap();
  await $(SchermataIniziale.chiaveAccedi).waitUntilVisible();
}

/// Apre la sezione Leghe e il modulo UI_LEG_4 per inserire un codice.
Future<void> _apriModuloAdesione(PatrolIntegrationTester $) async {
  await $(find.text('Leghe').last).tap();
  await $(const Key('vista_leghe_unisciti')).waitUntilVisible();
  await $(const Key('vista_leghe_unisciti')).tap();
  await $(const Key('form_adesione_lega_codice')).waitUntilVisible();
}

/// Crea una lega privata fittizia e restituisce nome e codice d'invito attivo.
Future<({String nome, String codice})> _creaLegaPrivata(
  PatrolIntegrationTester $,
) async {
  final String nome = _nomeUnivoco('Invito Calcetto');
  await _apriLeghe($);
  return _creaLegaDaSezioneLeghe($, nome);
}

/// Crea una lega privata usando il nome fittizio specificato.
Future<({String nome, String codice})> _creaLegaDaSezioneLeghe(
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

  return (nome: nome, codice: _codiceInvitoVisibile($));
}

/// Crea una lega nuova con l'amministratore e autentica il Giocatore non membro.
Future<({String nome, String codice})> _preparaInvitoPerMembro(
  PatrolIntegrationTester $,
) async {
  await _avviaEAccedi($, emailAdmin, passwordAdmin);
  final ({String nome, String codice}) invito = await _creaLegaPrivata($);
  await _esci($);
  await _accedi($, emailGiocatore, passwordGiocatore);
  return invito;
}

/// Inserisce il codice nel modulo e completa l'adesione alla lega.
Future<void> _aderisciConCodice(
  PatrolIntegrationTester $,
  String codice,
) async {
  await _apriModuloAdesione($);
  await $(const Key('form_adesione_lega_codice')).enterText(codice);
  await $(const Key('form_adesione_lega_conferma')).tap();
}

/// Estrae dalla dashboard il singolo codice alfanumerico mostrato all'utente.
String _codiceInvitoVisibile(PatrolIntegrationTester $) {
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
String _nomeUnivoco(String base) {
  final int suffisso = DateTime.now().microsecondsSinceEpoch % 100000000;
  return '$base $suffisso';
}
