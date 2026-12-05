import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rsvp.dart';

/// Esegue il test di sistema TC_3.2_4 sulla conferma dell'ultimo posto.
void main() {
  patrolTest('tc_3_2_4_rsvp_ultimo_posto_completa_la_partita', ($) async {
    // Preparazione TCS: Giocatore non iscritto, partita Aperta a 9/10.
    // Oracolo TCS: RSVP confermato, conteggio 10/10 e stato Completa.
    final ScenarioRsvp scenario = await preparaScenarioRsvp(
      statoPartita: 'Aperta',
      confermati: 9,
      giocatoreIscritto: false,
    );
    await avviaAppEAccedi($, scenario);
    await apriPartitaDiProva($, scenario);
    await verificaConteggioPartecipanti($, 9);
    verificaConfermaAbilitata($);

    await $('Ci sono').tap();

    final conferma = $(const Key('dettaglio_partita_rsvp_conferma'));
    await conferma.waitUntilVisible();
    expect(conferma, findsOneWidget);
    expect($(const Key('dettaglio_partita_rsvp_errore')), findsNothing);
    await verificaConteggioPartecipanti($, 10);
    await $('Completa').waitUntilVisible();
  });
}
