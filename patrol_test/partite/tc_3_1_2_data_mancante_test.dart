// Test di sistema Patrol TC_3.1_2 (RF_PAR_1).
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Input TCS: data e ora vuote, gli altri parametri compilati.
  // Oracolo TCS: nessun salvataggio e segnalazione dell'obbligatorieta'.
  patrolTest('tc_3_1_2_data_mancante_blocca_salvataggio', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await selezionaCampoMiloneSarno($);
    await premiCreaPartita($);

    expect(
      $(find.text('Data e ora della partita sono obbligatorie.')),
      findsOneWidget,
    );
  });
}
