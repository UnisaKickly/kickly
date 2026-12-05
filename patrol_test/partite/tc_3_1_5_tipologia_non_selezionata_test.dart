// Test di sistema Patrol TC_3.1_5 (RF_PAR_1).
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Input TCS: tipologia lasciata non selezionata.
  // Oracolo TCS: partita non registrata e richiesta di un formato.
  patrolTest('tc_3_1_5_tipologia_non_selezionata_blocca_creazione', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await $(find.text('5 vs 5')).tap();
    await selezionaDataEOra($);
    await selezionaCampoMiloneSarno($);
    await premiCreaPartita($);

    expect($(find.textContaining('Seleziona una tipologia')), findsOneWidget);
  });
}
