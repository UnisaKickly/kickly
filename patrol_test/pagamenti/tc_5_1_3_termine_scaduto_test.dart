// Test di sistema Patrol per RF_PAG_1: verifica che il pagamento non sia
// disponibile dopo la scadenza e che il Giocatore sia informato
// dell'annullamento, come richiesto dal flusso A3 di UC_PAG_1.
//
// Comando dalla radice del repository:
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_1_3_termine_scaduto_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
//
// Facoltativamente, per selezionare una partita con termine scaduto:
//     --dart-define=KICKLY_TEST_PARTITA_TC_5_1_3_ID=<uuid>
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
  'KICKLY_TEST_PARTITA_TC_5_1_3_ID',
);

void main() {
  // TC_5.1_3 (C12_TCS.md): per una quota non versata con termine scaduto, il
  // comando di pagamento deve essere assente e la UI deve segnalare l'A3.
  patrolTest('tc_5_1_3_termine_scaduto_blocca_il_pagamento', ($) async {
    if (emailTest.isEmpty || passwordTest.isEmpty) {
      fail(
        'Dati di test mancanti: specifica KICKLY_TEST_EMAIL e '
        'KICKLY_TEST_PASSWORD con --dart-define '
        '(vedi docs/test/patrol.md).',
      );
    }

    // Avvia l'app reale e accede con lo stesso flusso del test di
    // autenticazione, così il dettaglio è aperto da un Giocatore.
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

    // La partita deve essere ancora visibile come Completa nell'elenco mentre
    // il termine della quota è scaduto, così il test raggiunge il dettaglio
    // attraverso il normale percorso UI.
    await $('Partite').tap();
    await $.pumpAndSettle();
    final Finder partitaCompleta = partitaTestId.isEmpty
        ? find.ancestor(
            of: find.text('COMPLETA'),
            matching: find.byType(InkWell),
          )
        : find.byKey(Key('dashboard_partita_$partitaTestId'));
    if (partitaCompleta.evaluate().isEmpty) {
      fail(
        'Nessuna partita Completa visibile nella sezione Partite. '
        'Predisponi lo scenario fittizio con termine già scaduto oppure '
        'specifica facoltativamente KICKLY_TEST_PARTITA_TC_5_1_3_ID.',
      );
    }
    final Finder rigaPartita = partitaCompleta.first;
    await $(rigaPartita).waitUntilVisible();
    expect(
      $(find.descendant(of: rigaPartita, matching: find.text('COMPLETA'))),
      findsOneWidget,
    );
    await $(rigaPartita).tap();

    // I dati attesi identificano la partita della TCS e il conteggio completo.
    await $(const Key('dettaglio_partita_squadra')).waitUntilVisible();
    expect($('Calcetto 5 vs 5'), findsOneWidget);
    expect($('Centro Sportivo Arechi'), findsOneWidget);
    expect($('Campo 2'), findsOneWidget);
    expect($('10 di 10'), findsOneWidget);
    expect($('€ 6,00'), findsOneWidget);

    // Oracolo TCS / UC_PAG_1 A3: nessun comando che possa avviare un addebito;
    // il dettaglio dichiara che il termine è scaduto e la partita è annullata.
    expect($('Paga la quota'), findsNothing);
    expect($('Annullata'), findsOneWidget);
    expect(
      $(find.textContaining('Il termine per il versamento è scaduto')),
      findsOneWidget,
    );
    expect($(InterfacciaPagamento), findsNothing);
  });
}
