// Test di sistema TC_1.1_4 (RF_ACC_1, KCK-328), eseguito con Patrol sull'app
// reale e sul backend Supabase del team (docs/test/patrol.md).
//
// Sta in un file a parte perche' richiede che l'account
// arechi.gestione@gmail.com ESISTA gia' (pre-condizione della TCS): si lancia
// dopo TC_1.1_8, che lo crea. Non scrive dati: l'app rifiuta la registrazione.
//
// Comando (dalla radice del repo, emulatore avviato):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_1_4_email_gia_registrata_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'supporto_registrazione.dart';

void main() {
  // TC_1.1_4 (C12_TCS.md), frame LN2, LC2, FE2, UE1.
  // Preparazione: utente non registrato, connessione attiva, schermata di
  // registrazione (UI_2); nel sistema esiste gia' un account associato a
  // arechi.gestione@gmail.com (creato da TC_1.1_8).
  // Esito atteso: il sistema non crea un nuovo account, mostra l'errore e
  // propone di accedere o di usare un'email diversa (UC_ACC_1, E1).
  patrolTest('tc_1_1_4_email_gia_registrata_errore_e1', ($) async {
    await apriRegistrazione($);
    await compilaRegistrazione(
      $,
      nome: 'Luca',
      cognome: 'Esposito',
      email: 'arechi.gestione@gmail.com',
      password: 'Arechi2026',
      eta: '34',
    );
    await premiCreaAccount($);

    final String errore = await messaggioErrore($);
    expect(errore, contains('email'));
    expect(errore, contains('accedi'));
    verificaRestaSuRegistrazione($);
  });
}
