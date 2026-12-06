// Test di sistema Patrol TC_3.3_2 (RF_PAR_3).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_annullamento.dart';

void main() {
  // Verifica che l'Organizzatore non possa annullare una partita Conclusa.
  patrolTest('tc_3_3_2_annullamento_non_disponibile_partita_conclusa', (
    $,
  ) async {
    if (emailOrganizzatoreTest.isEmpty || passwordOrganizzatoreTest.isEmpty) {
      fail(
        'Credenziali fittizie mancanti: impostare '
        'KCK335_ORGANIZZATORE_EMAIL e KCK335_ORGANIZZATORE_PASSWORD '
        'con --dart-define.',
      );
    }

    // La partita Conclusa e' predisposta dallo script SQL.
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

    // Le partite Concluse dell'Organizzatore sono nel filtro "Disputate".
    await $('Partite').tap();
    await $(const Key('dashboard_partite')).waitUntilVisible();
    await $(const Key('dashboard_filtro_disputate')).tap();
    final Key partita = Key('dashboard_partita_$idPartitaTc332');
    await $(partita).waitUntilVisible();
    await $(partita).tap();
    await $('Dettaglio partita').waitUntilVisible();

    // Oracolo TCS: l'annullamento non e' disponibile e non avviene.
    expect($(const Key('dettaglio_partita_annulla')), findsNothing);
    expect($(const Key('dettaglio_partita_stato_annullata')), findsNothing);
  });
}
