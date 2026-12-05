// Test di sistema Patrol TC_3.1_7 (RF_PAR_1).
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Pre-condizione: riepilogo valido su slot libero.
  // Oracolo TCS: disconnessione alla conferma finale, nessun evento e retry.
  patrolTest('tc_3_1_7_errore_rete_riprova', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await selezionaDataEOra($, giorno: '23');
    await selezionaCampoMiloneSarno($, nomeCampo: 'Campo Test Rimborso');
    await premiCreaPartita($);
    await $('Riepilogo partita').waitUntilVisible();

    await $.native.disableWifi();
    await $.native.disableCellular();
    try {
      await $.scrollUntilVisible(
        finder: $('Pubblica la partita'),
        view: find.byType(SingleChildScrollView),
      );
      await $.scrollUntilVisible(
        finder: $('Pubblica la partita'),
        view: find.byType(SingleChildScrollView),
      );
      await $('Pubblica la partita').tap();
      await $.scrollUntilVisible(
        finder: $(const Key('dettaglio_partita_errore')),
        view: find.byType(SingleChildScrollView),
      );
      expect($(const Key('dettaglio_partita_errore')), findsOneWidget);
      expect($(find.text('Riprova')), findsOneWidget);
    } finally {
      await $.native.enableWifi();
      await $.native.enableCellular();
    }
  });
}
