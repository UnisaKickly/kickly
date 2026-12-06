// Test di sistema TC_1.2_7 (RF_ACC_2, KCK-329), eseguito con Patrol sull'app
// reale e sul backend Supabase del team (docs/test/patrol.md).
//
// Sta in un file a parte perche' crea l'account marco.rossi@gmail.com: va
// lanciato da solo, quando l'account NON esiste (pre-condizione della TCS).
// TC_1.2_7...11 vanno lanciati uno alla volta, ciascuno dopo che un PM ha
// cancellato l'utente dalla dashboard Supabase (Authentication > Users).
//
// Comando (dalla radice del repo, emulatore avviato):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_2_7_ruolo_non_confermato_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/features/utenza/presentation/form_onboarding.dart';
import 'package:patrol/patrol.dart';

import 'supporto_registrazione.dart';

void main() {
  // TC_1.2_7 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE2, SR1.
  // Preparazione: utente non registrato, connessione attiva, schermata di
  // registrazione (UI_2); nel sistema non esiste alcun account associato a
  // marco.rossi@gmail.com (lo controlla attendiSceltaRuolo).
  // Flusso: «Crea account» con dati validi; nella scelta del ruolo (UI_3)
  // l'utente non conferma alcun ruolo e chiude l'app; poi la riapre e accede
  // con email e password.
  // «Chiude e riapre l'app» e' simulato come approvato dal PM (commento
  // 11423): si chiude la sessione, si ricrea l'app da zero (riparte dalla
  // schermata iniziale senza sessione) e si rifa' l'accesso.
  // Esito atteso: l'account e' creato ma l'onboarding resta incompleto; al
  // nuovo accesso il sistema non mostra la dashboard e ripropone la scelta
  // del ruolo (UC_ACC_1, E3).
  patrolTest('tc_1_2_7_ruolo_non_confermato_riprende_scelta_ruolo', ($) async {
    const String email = 'marco.rossi@gmail.com';
    const String password = 'Kickly2026';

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

    // L'account e' creato: compare la scelta del ruolo (UI_3). Nessun ruolo
    // viene confermato.
    await attendiSceltaRuolo($, email);

    // Chiusura e riapertura dell'app (simulate): fine della sessione e nuova
    // istanza dell'app, che riparte dalla schermata iniziale (UI_1).
    await riapriAppSenzaSessione($);

    // Riapertura: l'utente accede con email e password (UI_7).
    await accediDallaSchermataIniziale($, email: email, password: password);

    // Oracolo: niente dashboard, si riparte dalla scelta del ruolo (UI_3).
    await $(FormOnboarding).waitUntilVisible();
    expect($(FormOnboarding), findsOneWidget);
    expect($(Dashboard), findsNothing);
  });
}
