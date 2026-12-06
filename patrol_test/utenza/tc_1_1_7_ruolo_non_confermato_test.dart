// Test di sistema TC_1.1_7 (RF_ACC_1, KCK-328), eseguito con Patrol sull'app
// reale e sul Supabase locale (docs/test/patrol.md).
//
// Sta in un file a parte perche' crea l'account arechi.gestione@gmail.com e la
// pre-condizione della TCS vuole che NON esista. Il test lo cancella prima di
// partire e a fine esecuzione (dati_prova_registrazione_gestore.dart), quindi
// si puo' ripetere e non dipende dall'ordine degli altri test.
//
// Comando (dalla radice del repo, emulatore avviato, Supabase locale acceso):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_1_7_ruolo_non_confermato_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/core/provider/autenticazione_provider.dart';
import 'package:kickly/core/provider/registrazione_provider.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/features/strutture/presentation/dashboard_gestore.dart';
import 'package:kickly/features/utenza/presentation/form_onboarding.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_registrazione_gestore.dart';
import 'supporto_registrazione.dart';

void main() {
  // TC_1.1_7 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE2, SR1.
  // Preparazione: utente non registrato, connessione attiva, schermata di
  // registrazione (UI_2); nel sistema non esiste alcun account associato a
  // arechi.gestione@gmail.com (lo controlla attendiSceltaRuolo).
  // Flusso: «Crea account» con dati validi; nella scelta del ruolo (UI_3)
  // l'utente non conferma alcun ruolo e chiude l'app; poi la riapre e accede
  // con email e password.
  // «Chiude e riapre l'app» e' simulato come approvato dal PM (KCK-329,
  // commento 11423): si chiude la sessione, si ricrea l'app da zero (riparte
  // dalla schermata iniziale senza sessione) e si rifa' l'accesso.
  // Esito atteso: l'account e' creato ma l'onboarding resta incompleto; al
  // nuovo accesso il sistema non mostra la dashboard e ripropone la scelta
  // del ruolo (UC_ACC_1, E3).
  patrolTest('tc_1_1_7_ruolo_non_confermato_riprende_scelta_ruolo', ($) async {
    const String email = 'arechi.gestione@gmail.com';
    const String password = 'Arechi2026';

    // Preparazione: l'account non deve esistere; lo si cancella anche a fine
    // test, cosi' il lancio successivo riparte dallo stesso stato.
    await eliminaAccountGestore();
    addTearDown(eliminaAccountGestore);

    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Luca',
      cognome: 'Esposito',
      email: email,
      password: password,
      eta: '34',
    );
    await premiCreaAccount($);

    // L'account e' creato: compare la scelta del ruolo (UI_3). Nessun ruolo
    // viene confermato.
    await attendiSceltaRuolo($, email);

    // Chiusura e riapertura dell'app (simulate): si chiude la sessione e si
    // ricrea l'app da zero con un nuovo ProviderContainer, come fa main() a
    // un nuovo avvio. L'app riparte dalla schermata iniziale (UI_1) senza
    // sessione.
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

    // Riapertura: l'utente accede con email e password (UI_7).
    await accediDallaSchermataIniziale($, email: email, password: password);

    // Oracolo: niente dashboard, si riparte dalla scelta del ruolo (UI_3).
    await $(FormOnboarding).waitUntilVisible();
    expect($(FormOnboarding), findsOneWidget);
    expect($(Dashboard), findsNothing);
    expect($(DashboardGestore), findsNothing);
  });
}
