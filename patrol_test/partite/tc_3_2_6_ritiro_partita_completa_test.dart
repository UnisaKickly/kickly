import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rsvp.dart';

/// Esegue il test di sistema TC_3.2_6 sul ritiro da una partita Completa.
void main() {
  patrolTest('tc_3_2_6_ritiro_partita_completa_riapre_un_posto', ($) async {
    // Preparazione TCS: Giocatore iscritto, partita Completa a 10/10.
    // Oracolo TCS: partecipazione rimossa, conteggio 9/10 e stato Aperta.
    final ScenarioRsvp scenario = await preparaScenarioRsvp(
      statoPartita: 'Completa',
      confermati: 10,
      giocatoreIscritto: true,
    );
    await avviaAppEAccedi($, scenario);
    await apriPartitaDiProva($, scenario);
    await verificaConteggioPartecipanti($, 10);
    expect($('Completa'), findsOneWidget);

    await $('Non ci sono').tap();

    final conferma = $(const Key('dettaglio_partita_rsvp_conferma'));
    await conferma.waitUntilVisible();
    expect(conferma, findsOneWidget);
    expect($(const Key('dettaglio_partita_rsvp_errore')), findsNothing);
    await verificaConteggioPartecipanti($, 9);
    // Stato «Aperta» (statechart): il dettaglio non mostra l'etichetta
    // «Aperta» ma «Completa» sparisce e compare il posto liberato.
    await $('1 posti liberi').waitUntilVisible();
    expect($('Completa'), findsNothing);
    expect($(const Key('dettaglio_partita_risposte_chiuse')), findsNothing);
    verificaConfermaAbilitata($);
  });
}
