// Test di sistema Patrol TC_3.1_2 (RF_PAR_1, KCK-333): data e ora mancanti.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_2_data_ora_mancante_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_2: con data e ora vuote il sistema impedisce il salvataggio e segnala
  // che data e ora sono obbligatorie.
  patrolTest('tc_3_1_2_data_ora_mancante_blocca_creazione', ($) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Input TCS: data/ora lasciati vuoti, gli altri campi compilati.
    await selezionaCampoMilone($, scenario);
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Oracolo TCS: obbligatorietà di data e ora, nessuna partita.
    expect(find.textContaining('obbligatorie'), findsOneWidget);
    await verificaCreazioneBloccata($, scenario);
  });
}
