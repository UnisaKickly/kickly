// Test di sistema TC_1.1_8 (RF_ACC_1, KCK-328), eseguito con Patrol sull'app
// reale e sul Supabase locale (docs/test/patrol.md).
//
// Sta in un file a parte perche' crea l'account arechi.gestione@gmail.com e la
// pre-condizione della TCS vuole che NON esista. Il test lo cancella prima di
// partire e a fine esecuzione (dati_prova_registrazione_gestore.dart), quindi
// si puo' ripetere e non dipende dall'ordine degli altri test.
//
// Comando (dalla radice del repo, emulatore avviato, Supabase locale acceso):
//   patrol test --device emulator-5554 \
//     -t patrol_test/utenza/tc_1_1_8_conferma_ruolo_gestore_test.dart \
//     --dart-define-from-file=config.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/strutture/presentation/dashboard_gestore.dart';
import 'package:kickly/features/utenza/presentation/form_player_card.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_registrazione_gestore.dart';
import 'supporto_registrazione.dart';

void main() {
  // TC_1.1_8 (C12_TCS.md), frame LN2, LC2, FE2, UE2, FP2, VE2, SR2.
  // Preparazione: utente non registrato, connessione attiva, schermata di
  // registrazione (UI_2); nel sistema non esiste alcun account associato a
  // arechi.gestione@gmail.com (lo controlla attendiSceltaRuolo).
  // Flusso: «Crea account» con dati validi; nella scelta del ruolo (UI_3)
  // l'utente seleziona «Gestore del campo» e preme «Conferma ruolo».
  // Esito atteso: il sistema crea l'account, registra il ruolo Gestore del
  // Campo e reindirizza alla configurazione della struttura sportiva
  // (UI_GES_1: elenco dei campi con «Aggiungi un campo», DashboardGestore)
  // (UC_ACC_1, flusso alternativo A1).
  patrolTest('tc_1_1_8_conferma_gestore_apre_configurazione_struttura', (
    $,
  ) async {
    const String email = 'arechi.gestione@gmail.com';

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
      password: 'Arechi2026',
      eta: '34',
    );
    await premiCreaAccount($);
    await attendiSceltaRuolo($, email);

    // Scelta del ruolo (UI_3): «Gestore del campo», poi «Conferma ruolo».
    await $(const Key('form_onboarding_gestore')).scrollTo().tap();
    await $(const Key('form_onboarding_conferma')).tap();

    // Oracolo: si apre la configurazione della struttura (UI_GES_1) e non la
    // Player Card del Giocatore (UI_4).
    await $(const Key('dashboard_gestore_aggiungi_campo'))
        .waitUntilVisible(timeout: const Duration(seconds: 20));
    expect($(DashboardGestore), findsOneWidget);
    expect($(FormPlayerCard), findsNothing);
  });
}
