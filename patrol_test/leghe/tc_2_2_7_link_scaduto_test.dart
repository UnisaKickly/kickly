// Test di sistema TC_2.2_7 (link scaduto) (RF_LEG_2, KCK-332), eseguito con Patrol
// sull'app reale (docs/test/patrol.md).
//
// Comando (dalla radice del repo): vedi l'elenco dei --dart-define in
// tc_2_2_1_11_generatore_gestione_inviti_test.dart, con -t su questo file.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:patrol/patrol.dart';

import 'supporto_inviti.dart';

void main() {
  // TC_2.2_7: un link d'invito scaduto deve mostrare UI_LEG_5 senza aprire la lega.
  patrolTest('tc_2_2_7_link_scaduto_rifiutato', ($) async {
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    await avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await apriLinkInvito(
      $,
      linkScadutoTcs,
      find.byKey(const Key('form_adesione_lega_non_valido')),
    );

    expect(find.textContaining('non è più'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });
}
