// Test di sistema Patrol TC_3.1_1 (RF_PAR_1, KCK-333): data e ora nel passato.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_1_data_passata_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_1: con una data passata il sistema blocca la creazione, non prenota
  // lo slot e invita a scegliere una data e un orario futuri validi.
  patrolTest('tc_3_1_1_data_passata_blocca_creazione', ($) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Input TCS: data passata, 19:00, Campo Milone Sarno, 5vs5, 10, pubblica.
    await selezionaOraDaSelettore($, scenario.dataPassata.hour, 0);
    await selezionaGiornoDaSelettore($, scenario.dataPassata);
    await selezionaCampoMilone($, scenario);
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Oracolo TCS: errore su data/ora, nessuna partita, nessuno slot.
    expect(
      find.text('Seleziona una data e un orario futuri validi.'),
      findsOneWidget,
    );
    await verificaCreazioneBloccata($, scenario);
  });
}
