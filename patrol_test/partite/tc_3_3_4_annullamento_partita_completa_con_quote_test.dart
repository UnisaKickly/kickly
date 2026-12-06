// Test di sistema Patrol TC_3.3_4 (RF_PAR_3).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_annullamento.dart';

void main() {
  // Verifica l'annullamento confermato dall'Organizzatore di una partita
  // Completa con tre quote versate.
  patrolTest('tc_3_3_4_annullamento_partita_completa_con_quote', ($) async {
    if (emailOrganizzatoreTest.isEmpty || passwordOrganizzatoreTest.isEmpty) {
      fail(
        'Credenziali fittizie mancanti: impostare '
        'KCK335_ORGANIZZATORE_EMAIL e KCK335_ORGANIZZATORE_PASSWORD '
        'con --dart-define.',
      );
    }

    // La partita completa, i dieci iscritti e le tre quote versate sono
    // predisposti sul backend di test.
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

    // Apre il dettaglio della partita Completa indicata dalla TCS.
    await $('Partite').tap();
    await $(const Key('dashboard_partite')).waitUntilVisible();
    final Key partita = Key('dashboard_partita_$idPartitaTc334');
    await $(partita).waitUntilVisible();
    await $(partita).tap();
    await $('Dettaglio partita').waitUntilVisible();
    await $(const Key('dettaglio_partita_annulla')).tap();

    // La conferma esplicita e' il passo richiesto dal test frame RA1.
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
