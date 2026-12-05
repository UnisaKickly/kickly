// Test di sistema Patrol TC_3.1_9 (RF_PAR_1).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Pre-condizione: utente membro di Amici del Calcetto.
  // Input TCS: 16/12/2026 20:00, Campo Milone Sarno, 5vs5, 10, privata.
  // Oracolo TCS: Aperta, slot prenotato, lega privata e conferma.
  patrolTest('tc_3_1_9_creazione_privata_mostra_conferma', ($) async {
    await accediEAttendiDashboard(
      $,
      email: emailCreazioneLegaTest,
      password: passwordCreazioneLegaTest,
    );
    await apriFormCreazioneLega($);
    await selezionaDataEOra($, giorno: '16');
    await selezionaCampoMiloneSarno($, nomeCampo: 'Campo Test Rimborso');
    await premiCreaPartita($);
    await $('Riepilogo partita').waitUntilVisible();
    expect($(find.text(nomeLegaAmiciCalcetto)), findsOneWidget);
    expect($(find.text('€ 6,00')), findsOneWidget);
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
      finder: $(const Key('dettaglio_partita_conferma')),
      view: find.byType(SingleChildScrollView),
    );
    expect($(find.textContaining('Stato: Aperta')), findsOneWidget);
  });
}
