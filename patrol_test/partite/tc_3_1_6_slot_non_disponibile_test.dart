// Test di sistema Patrol TC_3.1_6 (RF_PAR_1, KCK-333): slot orario non disponibile.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_6_slot_non_disponibile_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_6: con lo slot già prenotato il sistema non crea la partita, avvisa
  // che la fascia è occupata e suggerisce orari alternativi.
  patrolTest('tc_3_1_6_slot_occupato_blocca_creazione', ($) async {
    // Pre-condizione: lo slot delle 20:00 è già prenotato da un'altra partita.
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita(slotOccupato: true);
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Lo slot occupato non compare tra gli orari liberi: si inserisce a mano.
    await selezionaCampoMilone($, scenario);
    await selezionaGiornoDaSelettore($, scenario.slotLibero);
    await selezionaOraDaSelettore($, scenario.slotLibero.hour, 0);
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Oracolo TCS: fascia occupata con orari alternativi, nessuna nuova
    // partita e nessun nuovo slot bloccato (resta solo quello preesistente).
    const Key chiaveSlot = Key('form_creazione_partita_slot_non_disponibile');
    await $(chiaveSlot).waitUntilVisible();
    expect(
      find.descendant(
        of: find.byKey(chiaveSlot),
        matching: find.byType(OutlinedButton),
      ),
      findsWidgets,
    );
    await verificaCreazioneBloccata($, scenario, prenotazioniPreesistenti: 1);
  });
}
