// Test di sistema della Registrazione Giocatore (RF_ACC_2, KCK-329), eseguiti
// con Patrol sull'app reale e sul backend Supabase del team
// (docs/test/patrol.md).
//
// Un test per ogni test case di C12_TCS.md sez. 1.1.2, con gli stessi input e
// lo stesso oracolo. In questo file ci sono i test case che non creano un
// account (TC_1.2_1...6): gli altri (TC_1.2_7...11) richiedono che l'email
// della TCS non esista sul backend, quindi stanno ciascuno in un file a parte
// (tc_1_2_7_..., tc_1_2_8_..., ecc.), da lanciare uno alla volta dopo che un
// PM ha cancellato l'utente dalla dashboard Supabase.
//
// Comando (dalla radice del repo, emulatore avviato):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/registrazione_giocatore_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/utenza/presentation/form_onboarding.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

/// Chiave del messaggio di errore mostrato da FormRegistrazione (UI_2).
const Key chiaveErrore = Key('form_registrazione_errore');

/// Pulsante «Crea account» di UI_2.
const Key chiaveCreaAccount = Key('form_registrazione_continua');

void main() {
  // TC_1.2_1 (C12_TCS.md), frame LN1.
  // Preparazione: utente non registrato, connessione attiva, schermata di
  // registrazione (UI_2) aperta dalla schermata iniziale.
  // Esito atteso: il Nome supera i 30 caratteri; il sistema non crea
  // l'account, segnala l'errore sul campo Nome e l'utente resta su UI_2
  // (UC_ACC_1, E2).
  patrolTest('tc_1_2_1_nome_31_caratteri_non_registra', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Mariaimmacolataaddoloratagiusep',
      cognome: 'Rossi',
      email: 'marco.rossi@gmail.com',
      password: 'Kickly2026',
      eta: '26',
    );
    await premiCreaAccount($);

    final String errore = await messaggioErrore($);
    expect(errore, contains('nome'));
    expect(errore, isNot(contains('cognome')));
    verificaRestaSuRegistrazione($);
  });

  // TC_1.2_2 (C12_TCS.md), frame LN2, LC1.
  // Preparazione: come TC_1.2_1.
  // Esito atteso: il Cognome e' vuoto (ammessi da 1 a 30 caratteri); il
  // sistema non crea l'account, segnala l'errore sul campo Cognome e l'utente
  // resta su UI_2 (UC_ACC_1, E2).
  patrolTest('tc_1_2_2_cognome_vuoto_non_registra', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Marco',
      cognome: '',
      email: 'marco.rossi@gmail.com',
      password: 'Kickly2026',
      eta: '26',
    );
    await premiCreaAccount($);

    expect(await messaggioErrore($), contains('cognome'));
    verificaRestaSuRegistrazione($);
  });

  // TC_1.2_3 (C12_TCS.md), frame LN2, LC2, FE1.
  // Preparazione: come TC_1.2_1.
  // Esito atteso: l'email (senza @) non e' un indirizzo valido; il sistema non
  // crea l'account, segnala l'errore sul campo Email e l'utente resta su UI_2
  // (UC_ACC_1, E2).
  patrolTest('tc_1_2_3_email_senza_chiocciola_non_registra', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Marco',
      cognome: 'Rossi',
      email: 'marco.rossi.gmail.com',
      password: 'Kickly2026',
      eta: '26',
    );
    await premiCreaAccount($);

    expect(await messaggioErrore($), contains('email'));
    verificaRestaSuRegistrazione($);
  });

  // TC_1.2_4 (C12_TCS.md), frame LN2, LC2, FE2, UE1.
  // Preparazione: come TC_1.2_1; in piu' sul backend esiste gia' un account
  // marco.rossi@gmail.com (lo stesso account di prova di TC_1.3_4, vedi
  // docs/test/patrol.md, "Account di test").
  // Esito atteso: il sistema non crea un nuovo account, mostra l'errore e
  // propone di accedere o di usare un'email diversa (UC_ACC_1, E1).
  patrolTest('tc_1_2_4_email_gia_registrata_errore_e1', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Marco',
      cognome: 'Rossi',
      email: 'marco.rossi@gmail.com',
      password: 'Kickly2026',
      eta: '26',
    );
    await premiCreaAccount($);

    final String errore = await messaggioErrore($);
    expect(errore, contains('email'));
    expect(errore, contains('accedi'));
    verificaRestaSuRegistrazione($);
  });

  // TC_1.2_5 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP1.
  // Preparazione: come TC_1.2_1. L'esito non dipende dall'esistenza
  // dell'email: la password si controlla prima di contattare il backend.
  // Esito atteso: la password e' piu' corta di 8 caratteri; il sistema non
  // crea l'account, segnala che la password e' debole e l'utente resta su
  // UI_2 (UC_ACC_1, E2).
  patrolTest('tc_1_2_5_password_6_caratteri_debole', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Marco',
      cognome: 'Rossi',
      email: 'marco.rossi@gmail.com',
      password: 'Kick26',
      eta: '26',
    );
    await premiCreaAccount($);

    expect(await messaggioErrore($), contains('password'));
    verificaRestaSuRegistrazione($);
  });

  // TC_1.2_6 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE1.
  // Preparazione: come TC_1.2_5.
  // Esito atteso: l'eta' e' inferiore al minimo di 14 anni; il sistema non
  // crea l'account, segnala l'errore sul campo Eta' e l'utente resta su UI_2
  // (UC_ACC_1, E2).
  patrolTest('tc_1_2_6_eta_13_non_valida', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Marco',
      cognome: 'Rossi',
      email: 'marco.rossi@gmail.com',
      password: 'Kickly2026',
      eta: '13',
    );
    await premiCreaAccount($);

    expect(await messaggioErrore($), contains('età'));
    verificaRestaSuRegistrazione($);
  });
}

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
