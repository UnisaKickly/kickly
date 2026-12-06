// Funzioni di supporto comuni ai test di sistema della registrazione
// (RF_ACC_1 e RF_ACC_2, KCK-328 e KCK-329) eseguiti con Patrol
// (docs/test/patrol.md).
//
// Non e' un test (il nome non finisce in _test.dart): raccoglie i passi che
// ogni test case della TCS ripete, cioe' aprire UI_2 dalla schermata
// iniziale, inserire gli input, premere «Crea account» e leggere l'errore,
// cosi' ogni file di test contiene solo pre-condizione, input e oracolo.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/core/provider/autenticazione_provider.dart';
import 'package:kickly/core/provider/registrazione_provider.dart';
import 'package:kickly/features/utenza/presentation/form_onboarding.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

/// Chiave del messaggio di errore mostrato da FormRegistrazione (UI_2).
const Key chiaveErrore = Key('form_registrazione_errore');

/// Pulsante «Crea account» di UI_2.
const Key chiaveCreaAccount = Key('form_registrazione_continua');

/// Avvia l'app reale e apre la schermata di registrazione (UI_2) dalla
/// schermata iniziale (UI_1), come fa un utente non registrato.
///
/// Patrol cancella i dati dell'app prima di ogni test, quindi non c'e'
/// nessuna sessione salvata: lo si verifica per rispettare la pre-condizione.
Future<void> apriRegistrazione(PatrolIntegrationTester $) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);

  await $(SchermataIniziale.chiaveRegistrati).tap();
  await $(FormRegistrazione).waitUntilVisible();
}

/// Inserisce gli input della TCS nei campi di UI_2.
///
/// Un campo con valore vuoto viene lasciato vuoto, come nei test case in cui
/// la TCS dice «campo lasciato vuoto». `scrollTo` porta il campo in vista:
/// su un telefono il modulo e' piu' alto dello schermo.
Future<void> compilaRegistrazione(
  PatrolIntegrationTester $, {
  required String nome,
  required String cognome,
  required String email,
  required String password,
  required String eta,
}) async {
  final Map<String, String> valori = <String, String>{
    'form_registrazione_nome': nome,
    'form_registrazione_cognome': cognome,
    'form_registrazione_email': email,
    'form_registrazione_password': password,
    'form_registrazione_eta': eta,
  };
  for (final MapEntry<String, String> campo in valori.entries) {
    if (campo.value.isEmpty) {
      continue;
    }
    await $(Key(campo.key)).scrollTo().enterText(campo.value);
  }
}

/// Preme il pulsante «Crea account» (azione dell'utente nella TCS).
Future<void> premiCreaAccount(PatrolIntegrationTester $) async {
  expect($(chiaveCreaAccount).$('Crea account'), findsOneWidget);
  await $(chiaveCreaAccount).tap();
}

/// Aspetta il messaggio di errore di UI_2 e lo restituisce in minuscolo, per
/// controllare a quale campo si riferisce.
Future<String> messaggioErrore(PatrolIntegrationTester $) async {
  await $(chiaveErrore).waitUntilVisible();
  final Text testo = $.tester.widget<Text>(find.byKey(chiaveErrore));
  return (testo.data ?? '').toLowerCase();
}

/// Oracolo comune agli errori E1/E2: l'utente resta sulla schermata di
/// registrazione e l'account non e' stato creato (il pulsante e' ancora
/// «Crea account» e non si passa alla scelta del ruolo UI_3).
void verificaRestaSuRegistrazione(PatrolIntegrationTester $) {
  expect($(FormRegistrazione), findsOneWidget);
  expect($(FormOnboarding), findsNothing);
  expect($(chiaveCreaAccount).$('Crea account'), findsOneWidget);
}

/// Accede con email e password dalla schermata iniziale (UI_1 -> UI_7), come
/// fa l'utente quando riapre l'app nei test case con «chiude e riapre».
Future<void> accediDallaSchermataIniziale(
  PatrolIntegrationTester $, {
  required String email,
  required String password,
}) async {
  await $(SchermataIniziale.chiaveAccedi).waitUntilVisible();
  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(const Key('form_login_email')).waitUntilVisible();
  await $(const Key('form_login_email')).enterText(email);
  await $(const Key('form_login_password')).enterText(password);
  await $(const Key('form_login_accedi')).tap();
}

/// Dopo «Crea account» aspetta la scelta del ruolo (UI_3), cioe' che
/// l'account sia stato creato.
///
/// Controlla anche la pre-condizione «nel sistema non esiste alcun account
/// associato all'email»: se invece compare l'errore di UI_2 (per esempio
/// email gia' registrata), il test si ferma spiegando cosa fare, invece di
/// fallire piu' avanti con un errore poco chiaro.
Future<void> attendiSceltaRuolo(PatrolIntegrationTester $, String email) async {
  final DateTime limite = DateTime.now().add(const Duration(seconds: 20));
  while (DateTime.now().isBefore(limite)) {
    await $.pump(const Duration(milliseconds: 250));
    if ($(FormOnboarding).exists) {
      return;
    }
    if ($(chiaveErrore).exists) {
      final Text testo = $.tester.widget<Text>(find.byKey(chiaveErrore));
      fail(
        'Pre-condizione non rispettata o registrazione fallita: con $email '
        "l'app mostra «${testo.data}». Se l'account esiste gia', cancellarlo "
        'dalla dashboard Supabase (Authentication > Users) e rilanciare.',
      );
    }
  }
  fail(
    'La scelta del ruolo (UI_3) non compare entro 20 s dopo «Crea account».',
  );
}

/// Simula «l'utente chiude l'applicazione e la riapre» (approvato dal PM,
/// commento 11423 su KCK-329): chiude la sessione e ricrea l'app da zero con
/// un nuovo ProviderContainer, come fa main() a un nuovo avvio. L'app riparte
/// dalla schermata iniziale (UI_1) senza sessione.
Future<void> riapriAppSenzaSessione(PatrolIntegrationTester $) async {
  final ProviderContainer container = ProviderContainer();
  await container.read(autenticazioneControlProvider).logout();
  expect(
    container.read(autenticazioneControlProvider).autenticato,
    isFalse,
    reason: 'La sessione deve essere chiusa prima di riaprire l\'app.',
  );
  // Prima si smonta l'app vecchia (come alla chiusura), poi si monta quella
  // nuova con una chiave diversa, cosi' Flutter non riusa lo stato e il
  // router della vecchia istanza.
  await $.pumpWidget(const SizedBox.shrink());
  await $.pumpWidget(
    UncontrolledProviderScope(
      key: UniqueKey(),
      container: container,
      child: KicklyApp(
        sessioneProvider: container.read(sessioneAutenticazioneProvider),
        registrazioneControl: container.read(registrazioneControlProvider),
      ),
    ),
  );
  await $(SchermataIniziale).waitUntilVisible();
}

/// Registra l'account con i dati validi della TCS e conferma il ruolo
/// Giocatore in UI_3, fino ad arrivare alla Player Card (UI_4).
Future<void> registraEConfermaGiocatore(
  PatrolIntegrationTester $, {
  required String email,
  required String password,
}) async {
  await apriRegistrazione($);
  await compilaRegistrazione(
    $,
    nome: 'Marco',
    cognome: 'Rossi',
    email: email,
    password: password,
    eta: '26',
  );
  await premiCreaAccount($);
  await attendiSceltaRuolo($, email);

  // Scelta del ruolo (UI_3): «Giocatore», poi «Conferma ruolo».
  await $(const Key('form_onboarding_giocatore')).scrollTo().tap();
  await $(const Key('form_onboarding_conferma')).tap();
  await $(const Key('form_player_card_salva')).waitUntilVisible();
}
