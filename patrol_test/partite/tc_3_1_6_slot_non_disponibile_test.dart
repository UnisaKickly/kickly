// Test di sistema Patrol TC_3.1_6 (RF_PAR_1).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_creazione.dart';

void main() {
  // Pre-condizione: slot 15/12/2026 20:00 gia' prenotato.
  // Oracolo TCS: nessuna partita, avviso fascia occupata e alternative.
  patrolTest('tc_3_1_6_slot_occupato_rifiuta_creazione', ($) async {
    await accediEAttendiDashboard($);
    await apriFormCreazione($);
    await selezionaDataEOra($);
    await selezionaCampoMiloneSarno($);
    await premiCreaPartita($);

    expect(
      $(const Key('form_creazione_partita_slot_non_disponibile')),
      findsOneWidget,
    );
    expect(
      $(find.textContaining('Scegli un altro orario')),
      findsAtLeastNWidgets(1),
    );
  });
}
