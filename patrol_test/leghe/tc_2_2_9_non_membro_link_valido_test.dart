// Test di sistema TC_2.2_9 (non membro con link attivo) (RF_LEG_2, KCK-332), eseguito con Patrol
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
  // TC_2.2_9: un non membro che apre il link attivo aderisce alla lega.
  patrolTest('tc_2_2_9_non_membro_aderisce_da_link', ($) async {
    verificaCredenziali(
      emailGiocatoreNonMembro,
      passwordGiocatoreNonMembro,
      'Giocatore non membro',
    );
    verificaNomeGiocatoreNonMembro();
    await avviaEAccedi($, emailGiocatoreNonMembro, passwordGiocatoreNonMembro);
    await apriLinkInvito(
      $,
      linkValidoTcs,
      find.byKey(const Key('form_adesione_lega_conferma')),
    );
    await $(const Key('form_adesione_lega_conferma')).tap();

    await $(DashboardLega).waitUntilVisible();
    await $(nomeLegaInvitiTcs).waitUntilVisible();
    await $(nomeGiocatoreNonMembro).waitUntilVisible();
  });
}
