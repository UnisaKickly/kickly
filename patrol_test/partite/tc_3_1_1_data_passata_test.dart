// Test di sistema Patrol TC_3.1_1 (RF_PAR_1).
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Pre-condizione: account Giocatore autenticato e Campo Milone Sarno con
  // slot libero. Input TCS: 10/11/2026 19:00, data gia' passata.
  // Oracolo TCS: nessuna prenotazione e messaggio per una data futura valida.
  patrolTest('tc_3_1_1_data_passata_blocca_creazione', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await $('Seleziona data').tap();
    await $(find.byTooltip('Previous month')).tap();
    await $(find.text('10')).tap();
    await $('OK').tap();
    await $('Seleziona ora').tap();
    await $('OK').tap();
    await selezionaCampoMiloneSarno($);
    await premiCreaPartita($);

    expect(
      $(find.text('Seleziona una data e un orario futuri validi.')),
      findsAtLeastNWidgets(1),
    );
  });
}
