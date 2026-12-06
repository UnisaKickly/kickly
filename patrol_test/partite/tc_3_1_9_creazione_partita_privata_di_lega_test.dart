// Test di sistema Patrol TC_3.1_9 (RF_PAR_1, KCK-333): creazione corretta di una partita privata di lega.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_9_creazione_partita_privata_di_lega_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_9: la partita privata di lega si crea Aperta, con l'utente come
  // Organizzatore, lo slot prenotato e senza comparire nella bacheca pubblica.
  patrolTest('tc_3_1_9_creazione_partita_privata_di_lega', ($) async {
    // Pre-condizione: Giocatore membro della lega "Amici del Calcetto".
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita(conLega: true);
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartitaDiLega($, scenario);

    // Input TCS: slot libero alle 20:00 (giorno dopo), Campo Milone Sarno,
    // 5vs5, 10 partecipanti. In una lega la partita è sempre privata: la
    // casella «Partita privata» è spuntata e non modificabile.
    await selezionaCampoMilone($, scenario);
    await selezionaGiornoDaSelettore($, scenario.slotLega);
    await selezionaOrarioLibero($, '20:00');
    await premiCreaPartita($);

    // Riepilogo con la lega, la visibilità privata e la quota di 6,00 €.
    await $('Riepilogo partita').waitUntilVisible();
    expect(find.text(scenario.nomeLega), findsOneWidget);
    expect(find.textContaining('solo membri della lega'), findsOneWidget);
    expect(find.text('€ 6,00'), findsWidgets);
    await $('Pubblica la partita').tap();
    await $(const Key('dettaglio_partita_conferma')).waitUntilVisible();

    // Oracolo TCS: messaggio di conferma, partita Aperta e privata della
    // lega (quindi fuori dalla bacheca pubblica), utente Organizzatore e slot
    // prenotato.
    expect(find.textContaining('Stato: Aperta'), findsOneWidget);
    final partite = await scenario.partiteDelGiocatore();
    expect(partite, hasLength(1));
    expect(partite.single['stato'], 'Aperta');
    expect(partite.single['privacy'], 'privata');
    expect(partite.single['lega_id'], scenario.idLega);
    final prenotazioni = await scenario.prenotazioniDelCampo();
    expect(prenotazioni, hasLength(1));
    expect(prenotazioni.single['partita_id'], partite.single['id']);
  });
}
