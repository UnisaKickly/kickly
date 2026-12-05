import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rsvp.dart';

/// Esegue il test di sistema TC_3.2_5 sul ritiro con posti liberi.
void main() {
  patrolTest('tc_3_2_5_ritiro_presenza_libera_un_posto', ($) async {
    // Preparazione TCS: Giocatore iscritto, partita Aperta a 7/10.
    // Oracolo TCS: partecipazione rimossa, conteggio 6/10 e conferma.
    final ScenarioRsvp scenario = await preparaScenarioRsvp(
      statoPartita: 'Aperta',
      confermati: 7,
      giocatoreIscritto: true,
    );
    await avviaAppEAccedi($, scenario);
    await apriPartitaDiProva($, scenario);
    await verificaConteggioPartecipanti($, 7);
    verificaConfermaAbilitata($);

    await $('Non ci sono').tap();

    final conferma = $(const Key('dettaglio_partita_rsvp_conferma'));
    await conferma.waitUntilVisible();
    expect(conferma, findsOneWidget);
    expect($(const Key('dettaglio_partita_rsvp_errore')), findsNothing);
    await verificaConteggioPartecipanti($, 6);
  });
}
