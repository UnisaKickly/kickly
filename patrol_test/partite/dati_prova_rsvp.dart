import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

const String _emailGiocatoreTest = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String _passwordGiocatoreTest = String.fromEnvironment(
  'KICKLY_TEST_PASSWORD',
);

// Ogni ID punta a una fixture fittizia Supabase con le pre-condizioni del
// relativo TC; il test la raggiunge dalla lista UI e non interroga il DB.
const Map<String, String> _idPartitaPerTc = <String, String>{
  '3.2_1': String.fromEnvironment('KICKLY_TEST_RSVP_PARTITA_3_2_1_ID'),
  '3.2_2': String.fromEnvironment('KICKLY_TEST_RSVP_PARTITA_3_2_2_ID'),
  '3.2_3': String.fromEnvironment('KICKLY_TEST_RSVP_PARTITA_3_2_3_ID'),
  '3.2_4': String.fromEnvironment('KICKLY_TEST_RSVP_PARTITA_3_2_4_ID'),
  '3.2_5': String.fromEnvironment('KICKLY_TEST_RSVP_PARTITA_3_2_5_ID'),
  '3.2_6': String.fromEnvironment('KICKLY_TEST_RSVP_PARTITA_3_2_6_ID'),
};

/// Restituisce l'ID non segreto della partita fittizia predisposta per il TC.
String idPartitaProva(String idTc) {
  final String? id = _idPartitaPerTc[idTc];
  if (id == null || id.trim().isEmpty) {
    throw StateError(
      'ID partita di test mancante per TC_$idTc. '
      'Passa --dart-define=KICKLY_TEST_RSVP_PARTITA_${idTc.replaceAll('.', '_')}_ID=<id>.',
    );
  }
  return id;
}

/// Avvia l'app reale e autentica il Giocatore configurato per Patrol.
Future<void> avviaAppEAccedi(PatrolIntegrationTester $) async {
  if (_emailGiocatoreTest.isEmpty || _passwordGiocatoreTest.isEmpty) {
    fail(
      'Credenziali di test mancanti: usa '
      '--dart-define=KICKLY_TEST_EMAIL=<email-fittizia> e '
      '--dart-define=KICKLY_TEST_PASSWORD=<password-fittizia>.',
    );
  }

  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);

  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(const Key('form_login_email')).waitUntilVisible();
  await $(const Key('form_login_email')).enterText(_emailGiocatoreTest);
  await $(const Key('form_login_password')).enterText(_passwordGiocatoreTest);
  await $(const Key('form_login_accedi')).tap();
  await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
}

/// Apre dalla sezione Partite la card della fixture assegnata al TC.
/// Apre dalla sezione Partite la card della fixture assegnata al TC.
Future<void> apriPartitaDiProva(PatrolIntegrationTester $, String idTc) async {
  final String idPartita = idPartitaProva(idTc);
  await $('Partite').tap();

  if (idTc == '3.2_2') {
    await $(const Key('dashboard_filtro_disputate')).tap();
  }

  final Finder partita = find.byKey(Key('dashboard_partita_$idPartita'));
  await $(partita).scrollTo(
    view: find.byKey(const Key('dashboard_partite')),
    description: 'Partita fixture per TC_$idTc visibile nella sezione Partite',
  );
  await $(partita).tap();
  await $('Dettaglio partita').waitUntilVisible();
}

/// Legge dalla schermata il contatore dei partecipanti confermati.
Future<String> leggiConteggioPartecipanti(PatrolIntegrationTester $) async {
  final RegExp formatoConteggio = RegExp(r'^\d+ di \d+$');
  final Finder conteggio = find.byWidgetPredicate(
    (Widget widget) =>
        widget is Text && formatoConteggio.hasMatch(widget.data ?? ''),
  );
  final PatrolFinder testo = await $(conteggio)
      .waitUntilVisible(description: 'Contatore dei partecipanti confermati');
  return testo.text!;
}

/// Verifica il conteggio atteso dalla TCS dopo l'azione RSVP.
Future<void> verificaConteggioPartecipanti(
  PatrolIntegrationTester $,
  int attesi,
) async {
  expect(await leggiConteggioPartecipanti($), '$attesi di 10');
}

/// Verifica che il controllo RSVP «Ci sono» sia abilitato nella schermata.
void verificaConfermaAbilitata(PatrolIntegrationTester $) {
  final Finder pulsanteAttivo = find.ancestor(
    of: find.text('Ci sono'),
    matching: find.byWidgetPredicate(
      (Widget widget) => widget is FilledButton && widget.onPressed != null,
    ),
  );
  expect($(pulsanteAttivo), findsOneWidget);
}
