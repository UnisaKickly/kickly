import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rsvp.dart';

/// Esegue il test di sistema TC_3.2_1 sulla conferma RSVP duplicata.
void main() {
  patrolTest('tc_3_2_1_rsvp_duplicato_avvisa_senza_duplicare', ($) async {
    // Preparazione TCS: Giocatore autenticato, partita Aperta a 6/10 e
    // partecipazione del Giocatore già confermata.
    // Oracolo TCS: nessuna seconda iscrizione, conteggio 6/10 e avviso.
    final ScenarioRsvp scenario = await preparaScenarioRsvp(
      statoPartita: 'Aperta',
      confermati: 6,
      giocatoreIscritto: true,
    );
    await avviaAppEAccedi($, scenario);
    await apriPartitaDiProva($, scenario);
    await verificaConteggioPartecipanti($, 6);
    verificaConfermaAbilitata($);

    await $('Ci sono').tap();

    final avviso = $(const Key('dettaglio_partita_rsvp_errore'));
    await avviso.waitUntilVisible();
    expect(avviso, findsOneWidget);
    expect($(const Key('dettaglio_partita_rsvp_conferma')), findsNothing);
    await verificaConteggioPartecipanti($, 6);
  });
}
