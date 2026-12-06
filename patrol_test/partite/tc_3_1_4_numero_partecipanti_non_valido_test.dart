// Test di sistema Patrol TC_3.1_4 (RF_PAR_1, KCK-333): numero di partecipanti non valido.
//
// Pre-condizione, input e oracolo sono quelli della TCS (sez. 1.3.1). Le date
// sono relative a oggi (vedi dati_prova_creazione_partita.dart).
//
// Comando (Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 -t patrol_test/partite/tc_3_1_4_numero_partecipanti_non_valido_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione_partita.dart';

void main() {
  // TC_3.1_4: con 0 partecipanti il sistema blocca la procedura e richiede un
  // numero positivo e coerente con la tipologia.
  patrolTest('tc_3_1_4_numero_partecipanti_non_valido_blocca_creazione', (
    $,
  ) async {
    final ScenarioCreazionePartita scenario =
        await preparaScenarioCreazionePartita();
    await avviaAppEAccediCreazionePartita($, scenario);
    await apriFormCreazionePartita($);

    // Input TCS: slot libero, Campo Milone Sarno, 5vs5, partecipanti 0.
    await selezionaCampoMilone($, scenario);
    await selezionaGiornoDaSelettore($, scenario.slotLibero);
    await selezionaOrarioLibero($, '20:00');
    // Il contatore parte da 10 (minimo del 5vs5): dieci tocchi su «-» a 0.
    for (int tocco = 0; tocco < 10; tocco++) {
      await $(find.byTooltip('Riduci partecipanti')).tap();
    }
    await impostaPartitaPubblica($);
    await premiCreaPartita($);

    // Oracolo TCS: messaggio sul numero di partecipanti, nessuna partita.
    expect(find.textContaining('numero di partecipanti'), findsOneWidget);
    await verificaCreazioneBloccata($, scenario);
  });
}
