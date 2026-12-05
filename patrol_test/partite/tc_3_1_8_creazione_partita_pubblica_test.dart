// Test di sistema Patrol TC_3.1_8 (RF_PAR_1, KCK-333): creazione corretta di una partita pubblica.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_8_creazione_partita_pubblica_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_8: la partita si crea Aperta, l'utente ne è l'Organizzatore, lo slot
  // viene prenotato e compare il messaggio di conferma.
  patrolTest('tc_3_1_8_creazione_partita_pubblica_aperta', ($) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Input TCS: slot libero alle 20:00, Campo Milone Sarno (60,00 €), 5vs5,
    // 10 partecipanti, pubblica.
    await selezionaCampoMilone($, scenario);
    await selezionaGiornoDaSelettore($, scenario.slotLibero);
    await selezionaOrarioLibero($, '20:00');
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Riepilogo con la quota individuale calcolata: 60,00 € / 10 = 6,00 €.
    await $('Riepilogo partita').waitUntilVisible();
    expect(find.text('€ 6,00'), findsWidgets);
    await $('Pubblica la partita').tap();
    await $(const Key('dettaglio_partita_conferma')).waitUntilVisible();

    // Oracolo TCS: messaggio di conferma con stato Aperta...
    expect(find.textContaining('Stato: Aperta'), findsOneWidget);
    // ...partita Aperta e pubblica dell'utente (Organizzatore), slot
    // prenotato sul campo e Organizzatore tra i partecipanti confermati.
    final partite = await scenario.partiteDelGiocatore();
    expect(partite, hasLength(1));
    expect(partite.single['stato'], 'Aperta');
    expect(partite.single['privacy'], 'pubblica');
    expect(partite.single['lega_id'], isNull);
    final prenotazioni = await scenario.prenotazioniDelCampo();
    expect(prenotazioni, hasLength(1));
    expect(prenotazioni.single['partita_id'], partite.single['id']);
    final partecipazioni = await scenario.partecipazioniDellaPartita(
      partite.single['id'] as String,
    );
    expect(
      partecipazioni.map((riga) => riga['giocatore_id']),
      contains(scenario.idGiocatore),
    );
  });
}
