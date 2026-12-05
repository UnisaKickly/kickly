import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rsvp.dart';

/// Esegue il test di sistema TC_3.2_2 sulla risposta a partita Conclusa.
void main() {
  patrolTest('tc_3_2_2_rsvp_partita_conclusa_mostra_errore_senza_iscrivere', (
    $,
  ) async {
    // Preparazione TCS: Giocatore non iscritto, dettaglio di partita
    // Conclusa. Oracolo TCS: l'RSVP non viene registrato e compare un errore.
    final ScenarioRsvp scenario = await preparaScenarioRsvp(
      statoPartita: 'Conclusa',
      confermati: 8,
      giocatoreIscritto: false,
    );
    await avviaAppEAccedi($, scenario);
    await apriPartitaDiProva($, scenario, disputate: true);
    final String conteggioPrima = await leggiConteggioPartecipanti($);

    // Il tap è intenzionale anche se la UI dovesse disabilitare il pulsante:
    // in tal caso l'esito non soddisfa il flusso della TCS.
    await $('Ci sono').tap();

    final errore = $(const Key('dettaglio_partita_rsvp_errore'));
    await errore.waitUntilVisible();
    expect(errore, findsOneWidget);
    expect($(const Key('dettaglio_partita_rsvp_conferma')), findsNothing);
    expect(await leggiConteggioPartecipanti($), conteggioPrima);
  });
}
