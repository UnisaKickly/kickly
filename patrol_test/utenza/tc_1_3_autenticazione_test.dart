// Test di sistema dell'autenticazione (RF_ACC_3, TC_1.3_1...5 di
// docs/test/C12_TCS.md), eseguiti con Patrol sull'app reale e sul backend
// Supabase del team (KCK-309 spike, KCK-330 test case, docs/test/patrol.md).
//
// A differenza dei test in test/, qui non c'e' nessun mock: si avvia l'app come
// la avvierebbe un utente e si controlla cio' che compare sullo schermo.
//
// I test sono indipendenti dall'ordine di esecuzione: su Android l'orchestrator
// esegue ogni test in un processo separato e, con clearPackageData
// (android/app/build.gradle.kts), cancella i dati dell'app tra un test e
// l'altro, quindi anche la sessione salvata nel Secure Storage. Ogni test parte
// percio' da utente non autenticato (lo verifica avviaAppNonAutenticata) e,
// se gli serve una sessione (TC_1.3_5), fa il proprio login.
//
// Comando (dalla radice del repo; --device e' l'id dato da `adb devices`):
//   patrol test --device <id> \
//     -t patrol_test/utenza/tc_1_3_autenticazione_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/core/persistence/sessione_secure_storage.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/features/utenza/presentation/impostazioni_account.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_autenticazione.dart';

// Nomi usati dal test TC_1.3_4 dello spike KCK-309, lasciato invariato.
const String emailTest = emailAccountTest;
const String passwordTest = passwordAccountTest;

void main() {
  // TC_1.3_1 (C12_TCS.md), email con formato errato.
  // Preparazione (pre-condizione della TCS): esiste l'account Giocatore della
  // TCS con onboarding completato; l'utente non e' autenticato ed e' sulla
  // schermata di accesso (UI_7).
  // Esito atteso (oracolo TCS): l'accesso non va a buon fine perche' l'email
  // non e' un indirizzo valido; errore sul campo Email e l'utente resta sulla
  // schermata di accesso.
  patrolTest('tc_1_3_1_email_formato_errato_errore_campo', ($) async {
    verificaCredenzialiPresenti();
    await avviaAppNonAutenticata($);
    await apriSchermataAccesso($);

    // Input della TCS: marco.rossi@gmail (senza dominio di primo livello) e
    // la password dell'account, poi «Accedi».
    await eseguiLogin($, emailFormatoErrato, passwordAccountTest);
    await $.pumpAndSettle();

    // Oracolo: errore sul campo Email.
    expect(erroreCampo($, chiaveEmail), isNotNull);
    // Il riquadro d'errore generale (form_login_errore, quello del messaggio
    // generico di TC_1.3_2/3) non compare: l'errore e' solo sul campo Email.
    // Il test non controlla il testo dell'errore sul campo.
    expect($(chiaveErroreLogin), findsNothing);
    // L'utente resta sulla schermata di accesso, senza sessione.
    expect($(FormLogin), findsOneWidget);
    expect($(Dashboard), findsNothing);
    expect(await SessioneSecureStorage().hasAccessToken(), isFalse);
  });

  // TC_1.3_2 (C12_TCS.md), email non associata ad alcun account.
  // Preparazione (pre-condizione della TCS): come TC_1.3_1; in piu' nessun
  // account e' associato a giulia.bianchi@gmail.com (assunzione sul backend
  // condiviso, vedi dati_prova_autenticazione.dart).
  // Esito atteso (oracolo TCS): messaggio generico di credenziali non valide,
  // senza indicare quale dato e' errato; l'utente resta sulla schermata di
  // accesso.
  patrolTest('tc_1_3_2_email_non_registrata_credenziali_non_valide', ($) async {
    verificaCredenzialiPresenti();
    await avviaAppNonAutenticata($);
    await apriSchermataAccesso($);

    // Input della TCS: giulia.bianchi@gmail.com e la password Kickly2026.
    await eseguiLogin($, emailNonRegistrata, passwordAccountTest);

    // Oracolo: messaggio generico (testo fissato da D16), che non indica
    // quale dato e' errato: nessun errore sui singoli campi.
    await $(chiaveErroreLogin).waitUntilVisible();
    expect($(chiaveErroreLogin).text, messaggioCredenzialiNonValide);
    expect(erroreCampo($, chiaveEmail), isNull);
    expect(erroreCampo($, chiavePassword), isNull);
    // L'utente resta sulla schermata di accesso, senza sessione.
    expect($(FormLogin), findsOneWidget);
    expect($(Dashboard), findsNothing);
    expect(await SessioneSecureStorage().hasAccessToken(), isFalse);
  });

  // TC_1.3_3 (C12_TCS.md), password diversa da quella dell'account.
  // Preparazione (pre-condizione della TCS): come TC_1.3_1.
  // Esito atteso (oracolo TCS): messaggio generico di credenziali non valide,
  // senza indicare quale dato e' errato; l'utente resta sulla schermata di
  // accesso.
  patrolTest('tc_1_3_3_password_errata_credenziali_non_valide', ($) async {
    verificaCredenzialiPresenti();
    await avviaAppNonAutenticata($);
    await apriSchermataAccesso($);

    // Input della TCS: l'email dell'account e la password Kickly2025.
    await eseguiLogin($, emailAccountTest, passwordErrata);

    // Oracolo: lo stesso messaggio generico di TC_1.3_2 (D16), nessun
    // errore sui singoli campi.
    await $(chiaveErroreLogin).waitUntilVisible();
    expect($(chiaveErroreLogin).text, messaggioCredenzialiNonValide);
    expect(erroreCampo($, chiaveEmail), isNull);
    expect(erroreCampo($, chiavePassword), isNull);
    // L'utente resta sulla schermata di accesso, senza sessione.
    expect($(FormLogin), findsOneWidget);
    expect($(Dashboard), findsNothing);
    expect(await SessioneSecureStorage().hasAccessToken(), isFalse);
  });

  // TC_1.3_4 (C12_TCS.md), login corretto.
  // Preparazione (pre-condizione della TCS): nel backend esiste un account
  // Giocatore marco.rossi@gmail.com / Kickly2026 con onboarding completato;
  // l'utente non e' autenticato (Patrol cancella i dati dell'app prima di ogni
  // test; lo si verifica: l'app parte dalla schermata iniziale UI_1) e arriva
  // alla schermata di accesso (UI_7) dalla schermata iniziale.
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

    // Pre-condizione: l'utente non e' autenticato, quindi l'app parte dalla
    // schermata iniziale (UI_1) e non da una sessione salvata.
    expect($(SchermataIniziale), findsOneWidget);

    // Dalla schermata iniziale (UI_1) si apre la schermata di accesso (UI_7).
    await $(SchermataIniziale.chiaveAccedi).tap();
    await $(const Key('form_login_email')).waitUntilVisible();

    // Input della TCS: email e password, poi il pulsante «Accedi».
    await $(const Key('form_login_email')).enterText(emailTest);
    await $(const Key('form_login_password')).enterText(passwordTest);
    await $(const Key('form_login_accedi')).tap();

    // Oracolo: compare la dashboard del Giocatore (UI_6), cioe' la sezione
    // Home con la card del Giocatore autenticato (nel mock-up UI_6 la card
    // mostra nome e cognome dell'account della TCS), e non piu' la schermata
    // di accesso.
    await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
    expect($(Dashboard), findsOneWidget);
    expect($(const Key('dashboard_card_giocatore')), findsOneWidget);
    expect($('Marco Rossi'), findsOneWidget);
    expect($(const Key('form_login_email')), findsNothing);
    expect($(const Key('form_login_errore')), findsNothing);

    // "Avvia la sessione": il token di sessione e' salvato nel Secure Storage
    // del dispositivo (lo stesso che TC_1.3_5 controlla al rovescio).
    expect(await SessioneSecureStorage().hasAccessToken(), isTrue);
  });

  // TC_1.3_5 (C12_TCS.md), logout.
  // Preparazione (pre-condizione della TCS): l'utente e' autenticato come
  // Giocatore con l'account della TCS. Il test fa il proprio login (i dati
  // dell'app sono cancellati prima di ogni test) e dalla Home apre il tab
  // «Profilo», che nell'app e' la schermata ImpostazioniAccount con il
  // comando di disconnessione.
  // Esito atteso (oracolo TCS): il sistema chiude la sessione, rimuove dal
  // dispositivo il token di sessione salvato e mostra la schermata iniziale
  // (UI_1); riaprendo l'app l'utente deve accedere di nuovo.
  patrolTest('tc_1_3_5_logout_chiude_sessione_mostra_schermata_iniziale', (
    $,
  ) async {
    verificaCredenzialiPresenti();
    await avviaAppNonAutenticata($);
    await apriSchermataAccesso($);
    await eseguiLogin($, emailAccountTest, passwordAccountTest);
    await $(Dashboard).waitUntilVisible();
    expect(await SessioneSecureStorage().hasAccessToken(), isTrue);

    // Profilo -> impostazioni dell'account -> pulsante di disconnessione.
    await $(BottomNavigationBar).$('Profilo').tap();
    await $(ImpostazioniAccount).waitUntilVisible();
    await $(const Key('impostazioni_account_esci')).tap();

    // Oracolo: compare la schermata iniziale (UI_1) e la sessione e' chiusa.
    await $(SchermataIniziale).waitUntilVisible();
    expect($(Dashboard), findsNothing);
    expect($(ImpostazioniAccount), findsNothing);
    expect($(const Key('impostazioni_account_errore')), findsNothing);

    // "Riaprendo l'app l'utente deve accedere di nuovo": la prova principale
    // e' che il token di sessione non sia piu' sul dispositivo, perche'
    // all'avvio l'app ripristina la sessione solo da quel token. Patrol non
    // puo' riavviare da zero il processo dell'app dentro un test.
    expect(await SessioneSecureStorage().hasAccessToken(), isFalse);

    // Controllo aggiuntivo, NON un riavvio: Home e riapertura riportano in
    // primo piano lo stesso processo; l'app deve restare sulla schermata
    // iniziale e non tornare alla dashboard.
    await $.platform.mobile.pressHome();
    await $.platform.mobile.openApp();
    await $.pumpAndSettle();
    expect($(SchermataIniziale), findsOneWidget);
    expect($(Dashboard), findsNothing);
  });
}
