// Test di sistema Patrol TC_3.1_7 (RF_PAR_1, KCK-333): errore di connessione nel salvataggio.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_7_errore_connessione_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_7: se la rete cade prima della conferma finale il sistema non
  // registra la partita né blocca lo slot e invita a riprovare.
  patrolTest('tc_3_1_7_errore_connessione_non_registra_partita', ($) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Parametri validi su uno slot libero, fino al riepilogo.
    await selezionaCampoMilone($, scenario);
    await selezionaGiornoDaSelettore($, scenario.slotLibero);
    await selezionaOrarioLibero($, '20:00');
    await impostaPartitaPubblica($);
    await premiCreaPartita($);
    await $('Riepilogo partita').waitUntilVisible();

    // La rete cade subito prima della conferma finale.
    await $.platform.mobile.enableAirplaneMode();
    try {
      await $('Pubblica la partita').tap();
      await $(const Key('dettaglio_partita_errore')).waitUntilVisible();
      expect(
        find.textContaining('Impossibile contattare il server'),
        findsOneWidget,
      );
      expect($(const Key('dettaglio_partita_conferma')), findsNothing);
    } finally {
      await $.platform.mobile.disableAirplaneMode();
    }

    // Oracolo TCS: nessuna partita registrata e nessuno slot bloccato.
    expect(await conRiprova(scenario.partiteDelGiocatore), isEmpty);
    expect(await scenario.prenotazioniDelCampo(), isEmpty);
  });
}
