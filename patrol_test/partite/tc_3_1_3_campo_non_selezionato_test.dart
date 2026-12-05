// Test di sistema Patrol TC_3.1_3 (RF_PAR_1, KCK-333): struttura sportiva non selezionata.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_3_campo_non_selezionato_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_3: senza campo il sistema non crea la partita e chiede di
  // selezionare un campo valido.
  patrolTest('tc_3_1_3_campo_non_selezionato_blocca_creazione', ($) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Input TCS: data/ora validi, Campo "Nessuno". Senza campo la
    // disponibilità degli orari non c'è: giorno e orario si scelgono dai
    // selettori.
    await selezionaGiornoDaSelettore($, scenario.slotLibero);
    await selezionaOraDaSelettore($, scenario.slotLibero.hour, 0);
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Oracolo TCS: richiesta di selezionare un campo, nessuna partita.
    expect(find.text('Seleziona un campo.'), findsOneWidget);
    await verificaCreazioneBloccata($, scenario);
  });
}
