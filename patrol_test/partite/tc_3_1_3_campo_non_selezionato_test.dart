// Test di sistema Patrol TC_3.1_3 (RF_PAR_1).
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Input TCS: data 15/12/2026 20:00, nessun Campo selezionato.
  // Oracolo TCS: partita non creata e richiesta di selezionare un campo.
  patrolTest('tc_3_1_3_campo_non_selezionato_blocca_creazione', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await selezionaDataEOra($);
    await premiCreaPartita($);

    expect($(find.text('Seleziona un campo.')), findsAtLeastNWidgets(1));
  });
}
