// Test di sistema TC_1.2_11 (RF_ACC_2, KCK-329), eseguito con Patrol sull'app
// reale e sul backend Supabase del team (docs/test/patrol.md).
//
// Crea l'account marco.rossi@gmail.com: va lanciato da solo, quando
// l'account NON esiste (pre-condizione della TCS), dopo che un PM l'ha
// cancellato da Supabase (Authentication > Users).
//
// Comando (dalla radice del repo, emulatore avviato):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_2_11_registrazione_giocatore_completa_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:patrol/patrol.dart';

import 'supporto_registrazione.dart';

void main() {
  // TC_1.2_11 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2,
  // PD2, SPC2.
  // Preparazione: utente non registrato, schermata UI_2, nessun account per
  // marco.rossi@gmail.com (lo controlla attendiSceltaRuolo).
  // Flusso: «Crea account» con dati validi; in UI_3 «Giocatore» e «Conferma
  // ruolo»; in UI_4 l'utente seleziona «Centrocampista» e «Destro» e preme
  // «Salva e inizia».
  // Esito atteso: account creato, ruolo Giocatore registrato, Player Card
  // salvata (Centrocampista, piede destro) e dashboard con le statistiche
  // iniziali azzerate: 0 gol, 0 assist, 0 presenze, 0 MVP (UC_ACC_1, passo 9).
  patrolTest('tc_1_2_11_registrazione_completa_mostra_dashboard_azzerata', (
    $,
  ) async {
    await registraEConfermaGiocatore(
      $,
      email: 'marco.rossi@gmail.com',
      password: 'Kickly2026',
    );

    // Player Card (UI_4): ruolo e piede, poi «Salva e inizia».
    await $(const Key('form_player_card_ruolo_Centrocampista'))
        .scrollTo()
        .tap();
    await $(const Key('form_player_card_piede_Destro')).scrollTo().tap();
    await $(const Key('form_player_card_salva')).tap();

    // Oracolo 1: si apre la dashboard con la Player Card salvata.
    await $(Dashboard).waitUntilVisible();
    final Finder card = find.byKey(const Key('dashboard_card_giocatore'));
    expect(card, findsOneWidget);
    final String testoCard = tuttiITesti($, card);
    expect(testoCard, contains('Marco Rossi'));
    expect(testoCard, contains('Centrocampista'));
    expect(testoCard.toLowerCase(), contains('piede destro'));

    // Oracolo 2: statistiche iniziali azzerate, come scrive la TCS: «0 gol,
    // 0 assist, 0 presenze, 0 MVP», visibili nella dashboard.
    final String testoDashboard = tuttiITesti(
      $,
      find.byType(Dashboard),
    ).toLowerCase();
    for (final String statistica in <String>[
      '0 gol',
      '0 assist',
      '0 presenze',
      '0 mvp',
    ]) {
      expect(
        testoDashboard,
        contains(statistica),
        reason:
            'La dashboard deve mostrare «$statistica» (statistiche '
            'iniziali azzerate).',
      );
    }
  });
}

/// Unisce i testi dei widget Text sotto [radice], per controllare cosa vede
/// l'utente senza dipendere dalla struttura dei widget.
String tuttiITesti(PatrolIntegrationTester $, Finder radice) {
  final Iterable<Text> testi = $.tester.widgetList<Text>(
    find.descendant(of: radice, matching: find.byType(Text)),
  );
  return testi.map((Text t) => t.data ?? '').join(' | ');
}
