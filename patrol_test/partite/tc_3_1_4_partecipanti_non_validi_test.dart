// Test di sistema Patrol TC_3.1_4 (RF_PAR_1).
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Input TCS: 5vs5, numero partecipanti 0.
  // Oracolo TCS: blocco e richiesta di un numero positivo coerente.
  patrolTest('tc_3_1_4_partecipanti_zero_blocca_creazione', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await selezionaDataEOra($);
    await selezionaCampoMiloneSarno($);
    for (int i = 0; i < 10; i++) {
      await $(find.byTooltip('Riduci partecipanti')).tap();
    }
    await premiCreaPartita($);

    expect(
      $(find.textContaining('Il numero di partecipanti deve essere pari')),
      findsOneWidget,
    );
  });
}
