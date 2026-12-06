// Test di sistema TC_1.1_4 (RF_ACC_1, KCK-328), eseguito con Patrol sull'app
// reale e sul Supabase locale (docs/test/patrol.md).
//
// Sta in un file a parte perche' richiede che l'account
// arechi.gestione@gmail.com ESISTA gia' (pre-condizione della TCS). Il test lo
// crea da solo prima di partire e lo cancella a fine esecuzione
// (dati_prova_registrazione_gestore.dart): non dipende piu' da TC_1.1_8 e si
// puo' ripetere. L'app rifiuta la registrazione e non scrive altri dati.
//
// Comando (dalla radice del repo, emulatore avviato, Supabase locale acceso):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_1_4_email_gia_registrata_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_registrazione_gestore.dart';
import 'supporto_registrazione.dart';

void main() {
  // TC_1.1_4 (C12_TCS.md), frame LN2, LC2, FE2, UE1.
  // Preparazione: utente non registrato, connessione attiva, schermata di
  // registrazione (UI_2); nel sistema esiste gia' un account associato a
  // arechi.gestione@gmail.com (creato dal setup del test).
  // Esito atteso: il sistema non crea un nuovo account, mostra l'errore e
  // propone di accedere o di usare un'email diversa (UC_ACC_1, E1).
  patrolTest('tc_1_1_4_email_gia_registrata_errore_e1', ($) async {
    // Preparazione: l'account esiste gia'; a fine test lo si cancella.
    await creaAccountGestore();
    addTearDown(eliminaAccountGestore);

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
