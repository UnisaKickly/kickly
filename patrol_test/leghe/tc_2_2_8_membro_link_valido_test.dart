// Test di sistema TC_2.2_8 (membro con link attivo) (RF_LEG_2, KCK-332), eseguito con Patrol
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
  // TC_2.2_8: un membro che apre il link attivo deve ricevere l'avviso di doppia adesione.
  patrolTest('tc_2_2_8_membro_non_si_riunisce_da_link', ($) async {
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore membro');
    await avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await apriLinkInvito(
      $,
      linkValidoTcs,
      find.byKey(const Key('form_adesione_lega_conferma')),
    );
    await $(const Key('form_adesione_lega_conferma')).tap();

    verificaAvvisoGiaMembro($, nomeLegaInvitiTcs);
    expect($(DashboardLega), findsNothing);
  });
}
