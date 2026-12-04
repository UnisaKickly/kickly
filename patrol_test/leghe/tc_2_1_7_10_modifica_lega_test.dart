// Test di sistema della modifica dettagli lega (RF_LEG_1), eseguiti con Patrol
// sull'app reale e sul backend configurato in config.json.
//
// Comando (dalla radice del repo):
//   patrol test --device emulator-5554 \
//     -t patrol_test/leghe/tc_2_1_7_10_modifica_lega_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email-admin> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password-admin> \
//     --dart-define=KICKLY_TEST_MEMBER_EMAIL=<email-membro> \
//     --dart-define=KICKLY_TEST_MEMBER_PASSWORD=<password-membro>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart' show SchermataIniziale;
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:kickly/features/leghe/presentation/form_lega.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

// Credenziali configurabili, senza valori sensibili nel repository.
const String emailAdmin = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordAdmin = String.fromEnvironment('KICKLY_TEST_PASSWORD');
const String emailMembro = String.fromEnvironment('KICKLY_TEST_MEMBER_EMAIL');
const String passwordMembro = String.fromEnvironment(
  'KICKLY_TEST_MEMBER_PASSWORD',
);

// Registra esclusivamente i test della TCS eseguibili con i flussi UI disponibili.
void main() {
  // TC_2.1_7: un membro non amministratore non dispone del comando Modifica.
  patrolTest('tc_2_1_7_membro_non_puo_modificare_lega', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'amministratore');
    _verificaCredenziali(emailMembro, passwordMembro, 'membro');
    await _avviaEAccedi($, emailAdmin, passwordAdmin);

    final String nome = _nomeUnivoco('Amici del Calcetto');
    final String codiceInvito = await _creaLega($, nome);
    await _esci($);
    await _accedi($, emailMembro, passwordMembro);

    await _apriLeghe($);
    await $(const Key('vista_leghe_unisciti')).tap();
    await $(const Key('form_adesione_lega_codice')).waitUntilVisible();
    await $(const Key('form_adesione_lega_codice')).enterText(codiceInvito);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(DashboardLega).waitUntilVisible();
    await $(nome).waitUntilVisible();

    expect($('Modifica'), findsNothing);
  });

  // TC_2.1_8: il nome vuoto non viene salvato e il messaggio indica i limiti TCS.
  patrolTest('tc_2_1_8_nome_vuoto_non_salva_modifica', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'amministratore');
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    final String nomeOriginale = _nomeUnivoco('Amici del Calcetto');
    await _creaLega($, nomeOriginale);
    await _apriModifica($);

    await $(const Key('form_lega_nome')).enterText('');
    await $(const Key('form_lega_invia')).tap();
    await $(FormLega).waitUntilVisible();

    expect(find.textContaining('1 e 30 caratteri'), findsOneWidget);
    expect($(nomeOriginale), findsNothing);
  });

  // TC_2.1_9: la rinomina a un nome già creato viene rifiutata.
  patrolTest('tc_2_1_9_nome_duplicato_non_salva_modifica', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'amministratore');
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    final String nomeDuplicato = _nomeUnivoco('Calcetto Giovedì Sera');
    final String nomeDaModificare = _nomeUnivoco('Amici del Calcetto');
    await _creaLega($, nomeDuplicato);
    await _creaLega($, nomeDaModificare);
    // Ricarica l'elenco dal backend dopo aver creato entrambe le leghe.
    await _esci($);
    await _accedi($, emailAdmin, passwordAdmin);
    await _apriLeghe($);
    await $(nomeDaModificare).tap();
    await $(DashboardLega).waitUntilVisible();
    await _apriModifica($);

    await $(const Key('form_lega_nome')).enterText(nomeDuplicato);
    await $(const Key('form_lega_invia')).tap();
    await $(FormLega).waitUntilVisible();

    expect(find.textContaining('univoc'), findsOneWidget);
    expect($(nomeDaModificare), findsNothing);
  });

  // TC_2.1_10: l'amministratore salva il nuovo nome e la dashboard lo mostra.
  patrolTest('tc_2_1_10_rinomina_lega_aggiorna_dashboard', ($) async {
    _verificaCredenziali(emailAdmin, passwordAdmin, 'amministratore');
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    final String nomeOriginale = _nomeUnivoco('Amici del Calcetto');
    final String nuovoNome = _nomeUnivoco('Amici del Giovedì');
    await _creaLega($, nomeOriginale);
    await _apriModifica($);

    await $(const Key('form_lega_nome')).enterText(nuovoNome);
    await $(const Key('form_lega_invia')).tap();
    await $(DashboardLega).waitUntilVisible();
    await $(nuovoNome).waitUntilVisible();

    expect($(nomeOriginale), findsNothing);
    expect($(nuovoNome), findsOneWidget);
  });
}

/// Interrompe i test senza le credenziali richieste dalla pre-condizione.
void _verificaCredenziali(String email, String password, String ruolo) {
  if (email.isEmpty || password.isEmpty) {
    fail(
      'Credenziali di test per $ruolo mancanti: configura i dart-define '
      'indicati nel comando Patrol in testa a questo file.',
    );
  }
}

/// Avvia l'app reale e autentica il Giocatore previsto dalla pre-condizione TCS.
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

/// Completa il login usando la schermata iniziale oppure quella di accesso già aperta.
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

/// Chiude la sessione attraverso la schermata Profilo e attende il ritorno iniziale.
Future<void> _esci(PatrolIntegrationTester $) async {
  await $('Profilo').tap();
  await $(const Key('impostazioni_account_esci')).waitUntilVisible();
  await $(const Key('impostazioni_account_esci')).tap();
  await $(SchermataIniziale.chiaveAccedi).waitUntilVisible();
}

/// Apre la sezione Leghe, tornando alla sua schermata iniziale se già selezionata.
Future<void> _apriLeghe(PatrolIntegrationTester $) async {
  await $(find.text('Leghe').last).tap();
  await $(const Key('vista_leghe_crea')).waitUntilVisible();
}

/// Crea una lega privata selezionando formato e privacy e restituisce il codice.
Future<String> _creaLega(PatrolIntegrationTester $, String nome) async {
  await _apriLeghe($);
  await $(const Key('vista_leghe_crea')).tap();
  await $(const Key('form_lega_nome')).waitUntilVisible();
  await $(const Key('form_lega_nome')).enterText(nome);
  await $(const Key('form_lega_formato_5v5')).tap();
  await $(const Key('form_lega_privacy_privata')).tap();
  await $(const Key('form_lega_invia')).tap();
  await $(DashboardLega).waitUntilVisible();
  await $(nome).waitUntilVisible();
  return _codiceInvitoVisibile($);
}

/// Apre il modulo di modifica disponibile nella dashboard dell'amministratore.
Future<void> _apriModifica(PatrolIntegrationTester $) async {
  await $('Modifica').waitUntilVisible();
  await $('Modifica').tap();
  await $(const Key('form_lega_nome')).waitUntilVisible();
}

/// Restituisce il codice alfanumerico mostrato nella dashboard UI_LEG_3.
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

/// Aggiunge un suffisso numerico al dato TCS per isolare le esecuzioni sul backend condiviso.
String _nomeUnivoco(String base) {
  final int suffisso = DateTime.now().microsecondsSinceEpoch % 100000000;
  return '$base $suffisso';
}
