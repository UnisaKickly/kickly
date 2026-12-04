// Test di sistema TC_1.2_10 (RF_ACC_2, KCK-329), eseguito con Patrol sull'app
// reale e sul backend Supabase del team (docs/test/patrol.md).
//
// Crea l'account marco.rossi@gmail.com: va lanciato da solo, quando
// l'account NON esiste (pre-condizione della TCS), dopo che un PM l'ha
// cancellato da Supabase (Authentication > Users).
//
// Comando (dalla radice del repo, emulatore avviato):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_2_10_player_card_non_salvata_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/features/utenza/presentation/form_player_card.dart';
import 'package:patrol/patrol.dart';

import 'supporto_registrazione.dart';

void main() {
  // TC_1.2_10 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE2, SR2, RC2,
  // PD2, SPC1.
  // Preparazione: utente non registrato, schermata UI_2, nessun account per
  // marco.rossi@gmail.com (lo controlla attendiSceltaRuolo).
  // Flusso: «Crea account» con dati validi; in UI_3 «Giocatore» e «Conferma
  // ruolo»; in UI_4 l'utente seleziona «Centrocampista» e «Destro», poi
  // chiude l'app senza premere «Salva e inizia»; riapre l'app e accede con
  // email e password.
  // «Chiude e riapre l'app» e' simulato come approvato dal PM (commento
  // 11423): si chiude la sessione, si ricrea l'app da zero e si rifa'
  // l'accesso.
  // Esito atteso: al nuovo accesso il sistema non mostra la dashboard e
  // ripropone la configurazione della Player Card (UC_ACC_1, E3).
  patrolTest('tc_1_2_10_player_card_non_salvata_riprende_configurazione', (
    $,
  ) async {
    const String email = 'marco.rossi@gmail.com';
    const String password = 'Kickly2026';

    await registraEConfermaGiocatore($, email: email, password: password);

    // Player Card (UI_4): si scelgono ruolo e piede, senza salvare.
    await $(const Key('form_player_card_ruolo_Centrocampista'))
        .scrollTo()
        .tap();
    await $(const Key('form_player_card_piede_Destro')).scrollTo().tap();

    // Chiusura e riapertura dell'app (simulate), poi accesso (UI_7).
    await riapriAppSenzaSessione($);
    await accediDallaSchermataIniziale($, email: email, password: password);

    // Oracolo: niente dashboard, si riparte dalla Player Card (UI_4).
    await $(FormPlayerCard).waitUntilVisible();
    expect($(FormPlayerCard), findsOneWidget);
    expect($(Dashboard), findsNothing);
  });
}
