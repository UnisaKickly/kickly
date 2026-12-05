import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rsvp.dart';

/// Esegue il test di sistema TC_3.2_3 sulla conferma a capienza esaurita.
void main() {
  patrolTest('tc_3_2_3_rsvp_partita_completa_rifiuta_conferma', ($) async {
    // Preparazione TCS: Giocatore non iscritto, partita Completa a 10/10.
    // Oracolo TCS: iscrizione rifiutata, conteggio invariato e avviso
    // «Partita al completo».
    final ScenarioRsvp scenario = await preparaScenarioRsvp(
      statoPartita: 'Completa',
      confermati: 10,
      giocatoreIscritto: false,
    );
    await avviaAppEAccedi($, scenario);
    await apriPartitaDiProva($, scenario);
    await verificaConteggioPartecipanti($, 10);
    expect($('Completa'), findsOneWidget);

    await $('Ci sono').tap();

    final errore = $(const Key('dettaglio_partita_rsvp_errore'));
    await errore.waitUntilVisible();
    expect(errore, findsOneWidget);
    expect($('Partita al completo'), findsOneWidget);
    expect($(const Key('dettaglio_partita_rsvp_conferma')), findsNothing);
    await verificaConteggioPartecipanti($, 10);
  });
}
