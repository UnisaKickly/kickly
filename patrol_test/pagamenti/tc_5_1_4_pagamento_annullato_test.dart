// Test di sistema Patrol per RF_PAG_1: verifica che il Giocatore possa
// annullare il riepilogo e tornare al dettaglio senza versare la quota.
//
// Comando dalla radice del repository:
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_1_4_pagamento_annullato_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
//
// Facoltativamente, per selezionare una partita Completa specifica:
//     --dart-define=KICKLY_TEST_PARTITA_TC_5_1_4_ID=<uuid>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/pagamenti/presentation/interfaccia_pagamento.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

// Le credenziali e, facoltativamente, l'identificativo della partita di prova
// arrivano dall'ambiente e non sono conservati nel repository.
const String emailTest = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordTest = String.fromEnvironment('KICKLY_TEST_PASSWORD');
const String partitaTestId = String.fromEnvironment(
  'KICKLY_TEST_PARTITA_TC_5_1_4_ID',
);

void main() {
  // TC_5.1_4 (C12_TCS.md): annullare il riepilogo deve riportare alla partita
  // senza versare la quota, lasciando disponibile il comando di pagamento.
  patrolTest('tc_5_1_4_pagamento_annullato_senza_versamento', ($) async {
    if (emailTest.isEmpty || passwordTest.isEmpty) {
      fail(
        'Dati di test mancanti: specifica KICKLY_TEST_EMAIL e '
        'KICKLY_TEST_PASSWORD con --dart-define '
        '(vedi docs/test/patrol.md).',
      );
    }

    // Accede all'app come Giocatore con lo stesso flusso usato dagli altri
    // test Patrol di pagamento.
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

    // Usa l'id opzionale oppure cerca nella UI una partita Completa. Il
    // dettaglio controlla poi i dati previsti dalla TCS per questo scenario.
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
        'Predisponi lo scenario fittizio della TCS oppure specifica '
        'facoltativamente KICKLY_TEST_PARTITA_TC_5_1_4_ID.',
      );
    }
    final Finder rigaPartita = partitaCompleta.first;
    await $(rigaPartita).waitUntilVisible();
    expect(
      $(find.descendant(of: rigaPartita, matching: find.text('COMPLETA'))),
      findsOneWidget,
    );
    await $(rigaPartita).tap();

    // I dati attesi identificano la partita completa della TCS con quota
    // individuale di € 6,00 e termine di versamento futuro.
    await $(const Key('dettaglio_partita_squadra')).waitUntilVisible();
    expect($('Calcetto 5 vs 5'), findsOneWidget);
    expect($('Centro Sportivo Arechi'), findsOneWidget);
    expect($('Campo 2'), findsOneWidget);
    expect($('10 di 10'), findsOneWidget);
    expect($('€ 6,00'), findsOneWidget);

    // Apre il riepilogo dalla UI. Non conferma il pagamento: «Annulla» deve
    // tornare al dettaglio senza registrare il versamento.
    await $('Paga la quota').waitUntilVisible();
    await $('Paga la quota').tap();
    await $(InterfacciaPagamento).waitUntilVisible();

    // Verifica che il termine sia valido prima di annullare: il comando di
    // conferma deve essere abilitato e non deve apparire l'avviso di scadenza.
    final Finder confermaEPaga = find.widgetWithText(
      FilledButton,
      'Conferma e paga',
    );
    expect($(confermaEPaga), findsOneWidget);
    expect($.tester.widget<FilledButton>(confermaEPaga).onPressed, isNotNull);
    expect(
      $(find.textContaining('Il termine per il versamento è scaduto')),
      findsNothing,
    );
    expect(
      $(find.textContaining('la partita è stata annullata')),
      findsNothing,
    );

    await $('Annulla').tap();
    await $(const Key('dettaglio_partita_squadra')).waitUntilVisible();
    await $.pumpAndSettle();

    // Oracolo TCS / UC_PAG_1 A1: la quota resta da versare e il pagamento può
    // essere avviato di nuovo; non è stata raggiunta una schermata di esito.
    expect($(InterfacciaPagamento), findsNothing);
    expect($('Paga la quota'), findsOneWidget);
  });
}
