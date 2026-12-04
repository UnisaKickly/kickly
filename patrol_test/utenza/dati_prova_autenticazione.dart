// Dati di prova e passi comuni dei test di sistema dell'autenticazione
// (RF_ACC_3, TC_1.3_1...5 di docs/test/C12_TCS.md), eseguiti con Patrol (KCK-330).
//
// Tutti i dati sono fittizi e vengono dalla TCS. Le credenziali dell'account
// di test esistente non stanno nel codice: si passano con --dart-define
// (docs/test/patrol.md), come nello spike KCK-309.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

/// Email dell'account Giocatore della pre-condizione (TCS: marco.rossi@gmail.com).
const String emailAccountTest = String.fromEnvironment('KICKLY_TEST_EMAIL');

/// Password dell'account Giocatore della pre-condizione (TCS).
const String passwordAccountTest = String.fromEnvironment(
  'KICKLY_TEST_PASSWORD',
);

/// TC_1.3_1: email senza dominio di primo livello (TCS, test frame FE1).
const String emailFormatoErrato = 'marco.rossi@gmail';

/// TC_1.3_2: email a cui non e' associato alcun account (TCS, test frame RE1).
/// Assunzione: sul backend condiviso nessuno ha registrato questo indirizzo;
/// con la sola chiave anon non si puo' verificare dal test.
const String emailNonRegistrata = 'giulia.bianchi@gmail.com';

/// TC_1.3_3: password diversa da quella dell'account (TCS, test frame CP1).
const String passwordErrata = 'Kickly2025';

/// Messaggio generico di credenziali non valide, uguale per email non
/// registrata e password errata: lo fissa la decisione D16
/// (docs/modelli/DECISIONI_RAD.md), non il codice.
const String messaggioCredenzialiNonValide = 'Email o password non corretti';

/// Chiavi dei widget di FormLogin (UI_7) usate dai test.
const Key chiaveEmail = Key('form_login_email');
const Key chiavePassword = Key('form_login_password');
const Key chiaveAccedi = Key('form_login_accedi');
const Key chiaveErroreLogin = Key('form_login_errore');

/// Fa fallire subito il test se mancano le credenziali dell'account di test:
/// meglio un messaggio che spiega il comando che un errore oscuro piu' avanti.
void verificaCredenzialiPresenti() {
  if (emailAccountTest.isEmpty || passwordAccountTest.isEmpty) {
    fail(
      'Credenziali di test mancanti: lancia patrol test con '
      '--dart-define=KICKLY_TEST_EMAIL=<email> '
      '--dart-define=KICKLY_TEST_PASSWORD=<password> '
      '(vedi docs/test/patrol.md).',
    );
  }
}

/// Avvia l'app reale come all'apertura e controlla la pre-condizione
/// "utente non autenticato": l'app parte dalla schermata iniziale (UI_1).
Future<void> avviaAppNonAutenticata(PatrolIntegrationTester $) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
}

/// Dalla schermata iniziale (UI_1) apre la schermata di accesso (UI_7).
Future<void> apriSchermataAccesso(PatrolIntegrationTester $) async {
  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(chiaveEmail).waitUntilVisible();
}

/// Inserisce email e password in FormLogin e preme «Accedi»
/// (flusso: FormLogin -> AutenticazioneControl -> AccountRepository).
Future<void> eseguiLogin(
  PatrolIntegrationTester $,
  String email,
  String password,
) async {
  await $(chiaveEmail).enterText(email);
  await $(chiavePassword).enterText(password);
  await $(chiaveAccedi).tap();
}

/// Testo d'errore mostrato sotto un campo di FormLogin (null se non c'e').
String? erroreCampo(PatrolIntegrationTester $, Key chiaveCampo) {
  final TextField campo = $.tester.widget<TextField>(find.byKey(chiaveCampo));
  return campo.decoration?.errorText;
}
