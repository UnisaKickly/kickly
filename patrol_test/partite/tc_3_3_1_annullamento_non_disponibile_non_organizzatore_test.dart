// Test di sistema Patrol TC_3.3_1 (RF_PAR_3).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_annullamento.dart';

void main() {
  // Verifica che un Giocatore non Organizzatore non possa annullare la partita.
  patrolTest('tc_3_3_1_annullamento_non_disponibile_non_organizzatore', (
    $,
  ) async {
    if (emailGiocatoreNonOrganizzatoreTest.isEmpty ||
        passwordGiocatoreNonOrganizzatoreTest.isEmpty) {
      fail(
        'Credenziali fittizie mancanti: impostare '
        'KCK335_NON_ORGANIZZATORE_EMAIL e '
        'KCK335_NON_ORGANIZZATORE_PASSWORD con --dart-define.',
      );
    }

    // La partita aperta e la partecipazione del Giocatore sono predisposte
    // dallo script SQL; l'utente accede come non Organizzatore.
    await app.main();
    await $.pumpAndSettle();
    expect($(SchermataIniziale), findsOneWidget);
    await $(SchermataIniziale.chiaveAccedi).tap();
    await $(const Key('form_login_email')).waitUntilVisible();
    await $(const Key('form_login_email'))
        .enterText(emailGiocatoreNonOrganizzatoreTest);
    await $(const Key('form_login_password'))
        .enterText(passwordGiocatoreNonOrganizzatoreTest);
    await $(const Key('form_login_accedi')).tap();
    await $(Dashboard).waitUntilVisible();

    // Apre la partita prevista dalla pre-condizione della TCS.
    await $('Partite').tap();
    await $(const Key('dashboard_partite')).waitUntilVisible();
    final Key partita = Key('dashboard_partita_$idPartitaTc331');
    await $(partita).waitUntilVisible();
    await $(partita).tap();
    await $('Dettaglio partita').waitUntilVisible();

    // Oracolo TCS: il comando non e' disponibile e la partita non risulta
    // annullata.
    expect($(const Key('dettaglio_partita_annulla')), findsNothing);
    expect($(const Key('dettaglio_partita_stato_annullata')), findsNothing);
  });
}
