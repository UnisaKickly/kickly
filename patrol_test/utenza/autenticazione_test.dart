// Test end-to-end dell'autenticazione (RF_ACC_3), eseguito con Patrol
// sull'app reale e su un backend Supabase locale (KCK-309, docs/test/patrol.md).
//
// A differenza dei test in test/, qui non c'e' nessun mock: si avvia l'app come
// la avvierebbe un utente e si controlla cio' che compare sullo schermo.
//
// Comando (dalla radice del repo):
//   patrol test -t patrol_test/utenza/autenticazione_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

// Credenziali dell'account di test, passate da riga di comando con
// --dart-define: non stanno nel repository (AGENTS.md, regola sulle password).
const String emailTest = String.fromEnvironment('KICKLY_TEST_EMAIL');
const String passwordTest = String.fromEnvironment('KICKLY_TEST_PASSWORD');

void main() {
  // TC_1.3_4 (C12_TCS.md), login corretto.
  // Preparazione (pre-condizione della TCS): nel backend esiste un account
  // Giocatore marco.rossi@gmail.com / Kickly2026 con onboarding completato;
  // l'utente non e' autenticato (Patrol cancella i dati dell'app prima di ogni
  // test, quindi non c'e' una sessione salvata) e arriva alla schermata di
  // accesso (UI_7) dalla schermata iniziale.
  // Esito atteso (oracolo TCS): il sistema autentica l'utente, avvia la
  // sessione e mostra la dashboard del Giocatore (UI_6).
  patrolTest('tc_1_3_4_login_corretto_mostra_dashboard', ($) async {
    // Senza credenziali il test non puo' fare il login: meglio fallire subito
    // spiegando come lanciarlo che fallire piu' avanti con un errore oscuro.
    if (emailTest.isEmpty || passwordTest.isEmpty) {
      fail(
        'Credenziali di test mancanti: lancia patrol test con '
        '--dart-define=KICKLY_TEST_EMAIL=<email> '
        '--dart-define=KICKLY_TEST_PASSWORD=<password> '
        '(vedi docs/test/patrol.md).',
      );
    }

    // Avvia l'app reale (config, Supabase, router) come fa il sistema
    // operativo all'apertura.
    await app.main();
    await $.pumpAndSettle();

    // Dalla schermata iniziale (UI_1) si apre la schermata di accesso (UI_7).
    await $(SchermataIniziale.chiaveAccedi).tap();
    await $(const Key('form_login_email')).waitUntilVisible();

    // Input della TCS: email e password, poi il pulsante «Accedi».
    await $(const Key('form_login_email')).enterText(emailTest);
    await $(const Key('form_login_password')).enterText(passwordTest);
    await $(const Key('form_login_accedi')).tap();

    // Oracolo: compare la dashboard del Giocatore (UI_6) e nessun errore di
    // accesso.
    await $(Dashboard).waitUntilVisible();
    expect($(Dashboard), findsOneWidget);
    expect($(const Key('form_login_errore')), findsNothing);
  });
}
