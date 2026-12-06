// Test di sistema Patrol per RF_PAG_1: verifica che il Giocatore non possa
// pagare una seconda volta una quota già versata e che la UI lo segnali.
//
// Comando dalla radice del repository:
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_1_2_quota_gia_versata_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
//
// Facoltativamente, per selezionare una partita Completa specifica:
//     --dart-define=KICKLY_TEST_PARTITA_TC_5_1_2_ID=<uuid>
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
  'KICKLY_TEST_PARTITA_TC_5_1_2_ID',
);

void main() {
  // TC_5.1_2 (C12_TCS.md): una quota versata non deve esporre il comando di
  // pagamento; il dettaglio deve indicare «Quota già versata» senza un nuovo
  // addebito.
  patrolTest('tc_5_1_2_quota_gia_versata_non_ripagabile', ($) async {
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

    // Se non è passato un id opzionale, cerca una partita Completa nella
    // sezione Partite; il dettaglio sotto verifica i dati dello scenario TCS.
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
        'facoltativamente KICKLY_TEST_PARTITA_TC_5_1_2_ID.',
      );
    }
    final Finder rigaPartita = partitaCompleta.first;
    await $(rigaPartita).waitUntilVisible();
    expect(
      $(find.descendant(of: rigaPartita, matching: find.text('COMPLETA'))),
      findsOneWidget,
    );
    await $(rigaPartita).tap();

    // I dati attesi identificano lo scenario della TCS: partita Calcetto 5
    // vs 5, completa (10/10), al Centro Sportivo Arechi, con quota di € 6,00.
    await $(const Key('dettaglio_partita_squadra')).waitUntilVisible();
    expect($('Calcetto 5 vs 5'), findsOneWidget);
    expect($('Centro Sportivo Arechi'), findsOneWidget);
    expect($('Campo 2'), findsOneWidget);
    expect($('10 di 10'), findsOneWidget);
    expect($('€ 6,00'), findsOneWidget);

    // Oracolo TCS: quota già versata, nessun comando o schermata per avviare
    // un altro pagamento e messaggio esplicito «Quota già versata».
    expect($('Paga la quota'), findsNothing);
    expect($('Quota già versata'), findsOneWidget);
    expect($(InterfacciaPagamento), findsNothing);
  });
}
