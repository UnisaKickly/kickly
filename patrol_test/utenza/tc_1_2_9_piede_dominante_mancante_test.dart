// Test di sistema TC_1.2_9 (RF_ACC_2, KCK-329), eseguito con Patrol sull'app
// reale e sul backend Supabase del team (docs/test/patrol.md).
//
// Crea l'account marco.rossi@gmail.com: va lanciato da solo, quando
// l'account NON esiste (pre-condizione della TCS), dopo che un PM l'ha
// cancellato da Supabase (Authentication > Users).
//
// Comando (dalla radice del repo, emulatore avviato):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_2_9_piede_dominante_mancante_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/features/utenza/presentation/form_player_card.dart';
import 'package:patrol/patrol.dart';

import 'supporto_registrazione.dart';

void main() {
  // TC_1.2_9 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2, PD1.
  // Preparazione: utente non registrato, schermata UI_2, nessun account per
  // marco.rossi@gmail.com (lo controlla attendiSceltaRuolo).
  // Flusso: «Crea account» con dati validi; in UI_3 «Giocatore» e «Conferma
  // ruolo»; in UI_4 l'utente seleziona soltanto il ruolo «Centrocampista»
  // (nessun piede dominante selezionato) e prova a premere «Salva e inizia».
  // Esito atteso: la Player Card non viene salvata perche' manca il piede
  // dominante; «Salva e inizia» resta disattivato e l'utente resta su UI_4.
  patrolTest('tc_1_2_9_piede_dominante_mancante_non_salva_player_card', (
    $,
  ) async {
    await registraEConfermaGiocatore(
      $,
      email: 'marco.rossi@gmail.com',
      password: 'Kickly2026',
    );

    // Si seleziona soltanto il ruolo in campo «Centrocampista».
    await $(const Key('form_player_card_ruolo_Centrocampista'))
        .scrollTo()
        .tap();

    // Oracolo: il pulsante «Salva e inizia» e' disattivato...
    final FilledButton salva = $.tester.widget<FilledButton>(
      find.byKey(const Key('form_player_card_salva')),
    );
    expect(
      salva.onPressed,
      isNull,
      reason:
          'Manca il piede dominante: «Salva e inizia» deve restare '
          'disattivato.',
    );

    // ...e l'utente prova a premerlo: resta sulla Player Card (UI_4).
    await $(const Key('form_player_card_salva')).tap();
    await $.pump(const Duration(seconds: 2));
    expect($(FormPlayerCard), findsOneWidget);
    expect($(Dashboard), findsNothing);
  });
}
