// Test di sistema Patrol TC_3.1_5 (RF_PAR_1, KCK-333): tipologia non selezionata.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_5_tipologia_non_selezionata_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_5: senza tipologia il sistema non registra la partita e invita a
  // scegliere un formato di gioco.
  patrolTest('tc_3_1_5_tipologia_non_selezionata_blocca_creazione', ($) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Input TCS: slot libero, Campo Milone Sarno, tipologia nessuna, 10.
    await selezionaCampoMilone($, scenario);
    await selezionaGiornoDaSelettore($, scenario.slotLibero);
    await selezionaOrarioLibero($, '20:00');
    // Un nuovo tocco sul formato già selezionato (5 vs 5) lo deseleziona.
    await $('5 vs 5').scrollTo().tap();
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Oracolo TCS: richiesta di scegliere un formato, nessuna partita.
    expect(find.textContaining('Seleziona una tipologia'), findsOneWidget);
    await verificaCreazioneBloccata($, scenario);
  });
}
