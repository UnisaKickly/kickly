// Test di sistema Patrol TC_3.3_5 (RF_PAR_3).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_annullamento.dart';

void main() {
  // Verifica l'annullamento confermato di una partita Aperta senza quote
  // versate.
  patrolTest('tc_3_3_5_annullamento_partita_aperta_senza_quote', ($) async {
    if (emailOrganizzatoreTest.isEmpty || passwordOrganizzatoreTest.isEmpty) {
      fail(
        'Credenziali fittizie mancanti: impostare '
        'KCK335_ORGANIZZATORE_EMAIL e KCK335_ORGANIZZATORE_PASSWORD '
        'con --dart-define.',
      );
    }

    // La partita Aperta e i sei iscritti senza quote sono predisposti dallo
    // script SQL; il backend non contiene dati di persone reali.
    await app.main();
    await $.pumpAndSettle();
    expect($(SchermataIniziale), findsOneWidget);
    await $(SchermataIniziale.chiaveAccedi).tap();
    await $(const Key('form_login_email')).waitUntilVisible();
    await $(const Key('form_login_email')).enterText(emailOrganizzatoreTest);
    await $(const Key('form_login_password'))
        .enterText(passwordOrganizzatoreTest);
    await $(const Key('form_login_accedi')).tap();
    await $(Dashboard).waitUntilVisible();

    // Apre il dettaglio della partita Aperta prevista dalla TCS.
    await $('Partite').tap();
    await $(const Key('dashboard_partite')).waitUntilVisible();
    final Key partita = Key('dashboard_partita_$idPartitaTc335');
    await $(partita).waitUntilVisible();
    await $(partita).tap();
    await $('Dettaglio partita').waitUntilVisible();
    await $(const Key('dettaglio_partita_annulla')).tap();

    // Il caso richiede una conferma esplicita dell'Organizzatore.
    await $(find.textContaining('Annullare la partita?')).waitUntilVisible();
    final Finder confermaDialogo = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Annulla partita'),
    );
    await $(confermaDialogo).tap();
    await $(const Key('dettaglio_partita_annullamento_esito'))
        .waitUntilVisible();

    // Oracolo TCS: stato Annullata, conferma visibile e comando rimosso.
    expect($(const Key('dettaglio_partita_stato_annullata')), findsOneWidget);
    expect(
      $(const Key('dettaglio_partita_annullamento_esito')),
      findsOneWidget,
    );
    expect($(const Key('dettaglio_partita_annulla')), findsNothing);
  });
}
