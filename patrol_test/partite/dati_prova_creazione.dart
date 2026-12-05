// Dati di prova fittizi per i TC_3.1_1…9 (RF_PAR_1).
// Le credenziali arrivano soltanto da dart-define e non sono presenti nel repo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:kickly/features/strutture/domain/campo.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

const String emailCreazioneTest = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordCreazioneTest = String.fromEnvironment(
  'KICKLY_TEST_PASSWORD',
);
const String emailCreazioneLegaTest = String.fromEnvironment(
  'KCK333_LEGA_EMAIL',
);
const String passwordCreazioneLegaTest = String.fromEnvironment(
  'KCK333_LEGA_PASSWORD',
);
const String nomeCampoMiloneSarno = 'Campo Milone Sarno';
const String nomeLegaAmiciCalcetto = 'Amici del Calcetto KCK333';

/// Accede con un account fittizio e attende la dashboard del Giocatore.
Future<void> accediEAttendiDashboard(
  PatrolIntegrationTester $, {
  String? email,
  String? password,
}) async {
  final String emailEffettiva = email ?? emailCreazioneTest;
  final String passwordEffettiva = password ?? passwordCreazioneTest;
  if (emailEffettiva.isEmpty || passwordEffettiva.isEmpty) {
    fail(
      'Credenziali di test mancanti: usare KICKLY_TEST_EMAIL e '
      'KICKLY_TEST_PASSWORD, oppure KCK333_LEGA_EMAIL e '
      'KCK333_LEGA_PASSWORD per TC_3.1_9.',
    );
  }

  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(const Key('form_login_email')).waitUntilVisible();
  await $(const Key('form_login_email')).enterText(emailEffettiva);
  await $(const Key('form_login_password')).enterText(passwordEffettiva);
  await $(const Key('form_login_accedi')).tap();
  await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
}

/// Apre il form pubblico UI_PAR_2 dalla sezione Partite.
Future<void> apriFormCreazione(PatrolIntegrationTester $) async {
  await $('Partite').tap();
  await $(const Key('dashboard_crea_partita')).waitUntilVisible();
  await $(const Key('dashboard_crea_partita')).tap();
  await $('Crea partita').waitUntilVisible();
}

/// Apre il form privato della lega dalla relativa dashboard.
Future<void> apriFormCreazioneLega(PatrolIntegrationTester $) async {
  await $('Leghe').tap();
  await $.pumpAndSettle();
  await $(nomeLegaAmiciCalcetto).scrollTo();
  await $(nomeLegaAmiciCalcetto).tap();
  await $(DashboardLega).waitUntilVisible();
  await $('Crea partita di lega').waitUntilVisible();
  await $('Crea partita di lega').tap();
  await $('Crea partita').waitUntilVisible();
}

/// Seleziona il Campo Milone Sarno nel menu del form.
Future<void> selezionaCampoMiloneSarno(
  PatrolIntegrationTester $, {
  String nomeCampo = nomeCampoMiloneSarno,
}) async {
  await $(find.byType(DropdownButtonFormField<Campo>)).tap();
  await $.pumpAndSettle();
  final Finder voceCampo = find.textContaining(nomeCampo).last;
  await $(voceCampo).waitUntilVisible();
  await $(voceCampo).tap();
  await $(find.textContaining(nomeCampo)).waitUntilVisible();
}

/// Seleziona un giorno del mese corrente e l'orario predefinito 20:00.
Future<void> selezionaDataEOra(
  PatrolIntegrationTester $, {
  String giorno = '15',
}) async {
  await $('Seleziona data').tap();
  await $(find.text(giorno)).last.tap();
  await $('OK').tap();
  await $('Seleziona ora').tap();
  await $('OK').tap();
}

/// Preme il pulsante di invio del form evitando il titolo omonimo nell'AppBar.
Future<void> premiCreaPartita(PatrolIntegrationTester $) async {
  final Finder btn = find.widgetWithText(FilledButton, 'Crea partita');
  await $.scrollUntilVisible(
    finder: btn,
    view: find.byType(SingleChildScrollView),
  );
  await $(btn).tap();
}
