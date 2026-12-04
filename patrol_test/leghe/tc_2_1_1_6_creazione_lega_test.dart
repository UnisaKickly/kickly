// Test di sistema della creazione lega (RF_LEG_1), eseguiti con Patrol
// sull'app reale e sul backend configurato in config.json.
//
// Comando (dalla radice del repo):
//   patrol test --device emulator-5554 \
//     -t patrol_test/leghe/tc_2_1_1_6_creazione_lega_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart' show SchermataIniziale;
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:kickly/features/leghe/presentation/form_lega.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

// Credenziali fittizie dell'account Giocatore, fornite via --dart-define.
const String emailAdmin = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordAdmin = String.fromEnvironment('KICKLY_TEST_PASSWORD');

// Registra esclusivamente i test della TCS eseguibili con i flussi UI disponibili.
void main() {
  // TC_2.1_1: il nome vuoto viene rifiutato con l'indicazione dei limiti TCS.
  patrolTest('tc_2_1_1_nome_vuoto_blocca_creazione', ($) async {
    _verificaCredenziali();
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    await _apriLeghe($);
    await $(const Key('vista_leghe_crea')).tap();
    await $(const Key('form_lega_nome')).waitUntilVisible();
    await $(const Key('form_lega_nome')).enterText('');
    await _inviaConTastoDone($);

    await $(find.textContaining('1 e 30 caratteri')).waitUntilVisible();
    expect(find.textContaining('1 e 30 caratteri'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.1_2: il nome creato nella preparazione viene riutilizzato per
  // verificare che una lega duplicata sia rifiutata.
  patrolTest('tc_2_1_2_nome_duplicato_viene_rifiutato', ($) async {
    _verificaCredenziali();
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    final String nome = _nomeUnivoco('Calcetto Giovedì Sera');
    await _creaLega($, nome);

    await _apriLeghe($);
    await $(const Key('vista_leghe_crea')).tap();
    await $(const Key('form_lega_nome')).waitUntilVisible();
    await $(const Key('form_lega_nome')).enterText(nome);
    await _inviaConTastoDone($);

    await $(find.textContaining('univoc')).waitUntilVisible();
    expect(find.textContaining('univoc'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.1_3: senza una tipologia selezionata la creazione viene rifiutata.
  patrolTest('tc_2_1_3_tipologia_non_selezionata_blocca_creazione', ($) async {
    _verificaCredenziali();
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    await _apriLeghe($);
    await $(const Key('vista_leghe_crea')).tap();
    await $(const Key('form_lega_nome')).waitUntilVisible();
    await $(const Key('form_lega_nome'))
        .enterText(_nomeUnivoco('Amici del Calcetto'));
    await $(const Key('form_lega_privacy_privata')).tap();
    await $(const Key('form_lega_invia')).tap();
    await $(FormLega).waitUntilVisible();

    expect(find.text('Scegli una tipologia di match valida'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.1_4: senza una privacy selezionata la creazione viene rifiutata.
  patrolTest('tc_2_1_4_privacy_non_selezionata_blocca_creazione', ($) async {
    _verificaCredenziali();
    await _avviaEAccedi($, emailAdmin, passwordAdmin);
    await _apriLeghe($);
    await $(const Key('vista_leghe_crea')).tap();
    await $(const Key('form_lega_nome')).waitUntilVisible();
    await $(const Key('form_lega_nome'))
        .enterText(_nomeUnivoco('Amici del Calcetto'));
    await $(const Key('form_lega_formato_5v5')).tap();
    await $(const Key('form_lega_invia')).tap();
    await $(FormLega).waitUntilVisible();

    expect(
      find.text("Scegli se la lega e' Pubblica o Privata"),
      findsOneWidget,
    );
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.1_5: la lega privata viene creata, il creatore è ADMIN e i codici
  // d'invito mostrati per due leghe distinte non coincidono.
  patrolTest('tc_2_1_5_creazione_privata_genera_invito', ($) async {
    _verificaCredenziali();
    await _avviaEAccedi($, emailAdmin, passwordAdmin);

    final String primoCodice = await _creaLega(
      $,
      _nomeUnivoco('Amici del Calcetto'),
    );
    expect($('ADMIN'), findsOneWidget);

    final String secondoCodice = await _creaLega(
      $,
      _nomeUnivoco('Amici del Calcetto'),
    );
    expect(secondoCodice, isNot(primoCodice));
  });

  // TC_2.1_6: la lega pubblica è creata e la ricerca deve permettere
  // di trovarla e aprirla senza usare il codice d'invito.
  patrolTest('tc_2_1_6_creazione_lega_pubblica', ($) async {
    _verificaCredenziali();
    await _avviaEAccedi($, emailAdmin, passwordAdmin);

    final String nome = _nomeUnivoco('Calcio Aperto Salerno');
    final String codiceInvito = await _creaLega($, nome, pubblica: true);
    expect($('ADMIN'), findsOneWidget);
    expect(codiceInvito, matches(RegExp(r'^[A-HJ-NP-Z2-9]{8}$')));

    await _apriLeghe($);
    final Finder ricercaLeghePubbliche = find.text('Cerca leghe pubbliche');
    expect(ricercaLeghePubbliche, findsOneWidget);
    await $(ricercaLeghePubbliche).tap();
    await $(nome).waitUntilVisible();
    await $(nome).tap();
    await $(DashboardLega).waitUntilVisible();
    expect($(nome), findsOneWidget);
  });
}

/// Simula l'azione Done della tastiera sul campo nome.
Future<void> _inviaConTastoDone(PatrolIntegrationTester $) async {
  await $.tester.testTextInput.receiveAction(TextInputAction.done);
  await $.tester.pumpAndSettle();
}

/// Interrompe il test subito se mancano le credenziali passate da riga di comando.
void _verificaCredenziali() {
  if (emailAdmin.isEmpty || passwordAdmin.isEmpty) {
    fail(
      'Credenziali di test mancanti: aggiungi '
      '--dart-define=KICKLY_TEST_EMAIL=<email> '
      '--dart-define=KICKLY_TEST_PASSWORD=<password> '
      'al comando Patrol (vedi docs/test/patrol.md).',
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

/// Apre la sezione Leghe, tornando alla sua schermata iniziale se già selezionata.
Future<void> _apriLeghe(PatrolIntegrationTester $) async {
  await $(find.text('Leghe').last).tap();
  await $(const Key('vista_leghe_crea')).waitUntilVisible();
}

/// Crea una lega privata (o pubblica se richiesto) e restituisce il codice mostrato.
Future<String> _creaLega(
  PatrolIntegrationTester $,
  String nome, {
  bool pubblica = false,
}) async {
  await _apriLeghe($);
  await $(const Key('vista_leghe_crea')).tap();
  await $(const Key('form_lega_nome')).waitUntilVisible();
  await $(const Key('form_lega_nome')).enterText(nome);
  await $(const Key('form_lega_formato_5v5')).tap();
  await $(
    Key(pubblica ? 'form_lega_privacy_pubblica' : 'form_lega_privacy_privata'),
  ).tap();
  await $(const Key('form_lega_invia')).tap();
  await $(DashboardLega).waitUntilVisible();
  await $(nome).waitUntilVisible();
  return _codiceInvitoVisibile($);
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
