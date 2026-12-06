// Test di sistema Patrol per RF_PAG_1: verifica che una partita Aperta non
// esponga il pagamento della quota, perché il numero di partecipanti non è
// stato raggiunto e l'entry condition di UC_PAG_1 non è soddisfatta.
//
// Comando dalla radice del repository:
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_1_1_partita_non_completa_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
//
// Facoltativamente, per selezionare una partita Aperta specifica:
//     --dart-define=KICKLY_TEST_PARTITA_TC_5_1_1_ID=<uuid>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/pagamenti/presentation/interfaccia_pagamento.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

// Le credenziali e, facoltativamente, l'identificativo della partita fittizia
// arrivano dall'ambiente di test e non sono conservati nel repository.
const String emailTest = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordTest = String.fromEnvironment('KICKLY_TEST_PASSWORD');
const String partitaTestId = String.fromEnvironment(
  'KICKLY_TEST_PARTITA_TC_5_1_1_ID',
);

void main() {
  // TC_5.1_1 (C12_TCS.md): controlla che una partita Aperta con posti liberi
  // non permetta di avviare il pagamento né raggiungere la schermata Checkout.
  patrolTest('tc_5_1_1_partita_non_completa_non_mostra_pagamento', ($) async {
    if (emailTest.isEmpty || passwordTest.isEmpty) {
      fail(
        'Dati di test mancanti: specifica KICKLY_TEST_EMAIL, '
        'KICKLY_TEST_PASSWORD con --dart-define '
        '(vedi docs/test/patrol.md).',
      );
    }

    // Avvia l'app reale e accede con lo stesso flusso del test di
    // autenticazione, così il dettaglio viene aperto da un Giocatore.
    await app.main();
    await $.pumpAndSettle();
    expect($(SchermataIniziale), findsOneWidget);
    await $(SchermataIniziale.chiaveAccedi).tap();
    await $(const Key('form_login_email')).waitUntilVisible();
    await $(const Key('form_login_email')).enterText(emailTest);
    await $(const Key('form_login_password')).enterText(passwordTest);
    await $(const Key('form_login_accedi')).tap();
    await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
    expect($(Dashboard), findsOneWidget);

    // Usa l'id fornito facoltativamente oppure individua la prima partita
    // Aperta mostrata dalla UI, senza richiedere un parametro aggiuntivo.
    await $('Partite').tap();
    final Finder partitaAperta = partitaTestId.isEmpty
        ? find.ancestor(of: find.text('APERTA'), matching: find.byType(InkWell))
        : find.byKey(Key('dashboard_partita_$partitaTestId'));
    if (partitaAperta.evaluate().isEmpty) {
      fail(
        'Nessuna partita Aperta visibile nella sezione Partite. '
        'Predisponi una partita di prova oppure specifica facoltativamente '
        'KICKLY_TEST_PARTITA_TC_5_1_1_ID.',
      );
    }
    final Finder rigaPartita = partitaAperta.first;
    await $(rigaPartita).waitUntilVisible();
    expect(
      $(find.descendant(of: rigaPartita, matching: find.text('APERTA'))),
      findsOneWidget,
    );
    await $(rigaPartita).tap();

    // La partita è ancora Aperta e ha posti liberi: secondo l'oracolo TCS il
    // pagamento non è disponibile e non può quindi essere avviato/addebitato.
    await $(const Key('dettaglio_partita_squadra')).waitUntilVisible();
    expect($(find.textContaining('posti liberi')), findsOneWidget);
    expect($('Paga la quota'), findsNothing);
    expect($(InterfacciaPagamento), findsNothing);
  });
}
