// Test di sistema Patrol per RF_PAG_3 (Rimborso quote), limitati ai casi
// TC_5.3_1 e TC_5.3_2 della TCS §1.5.3. Ogni caso crea una fixture locale
// indipendente tramite dati_prova_rimborso_quote.dart e la rimuove al termine.
//
// TC_5.3_3 (ERM1) sta in tc_5_3_3_rimborso_rifiutato_test.dart: il rifiuto del
// fornitore si ottiene con una Checkout Session Stripe inesistente.
// TC_5.3_4 (ERM2) resta «non eseguito» e non ha un patrolTest: una fixture solo
// DB non contiene Checkout Session o PaymentIntent Stripe reali. KCK-361 usa il
// fetch di rete reale della Edge Function per leggere la sessione e chiedere il
// rimborso; senza un pagamento Stripe di test davvero eseguito non è possibile
// riprodurre il rimborso confermato, come concordato con i PM sullo schema di
// KCK-338.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dashboard.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_rimborso_quote.dart';

/// Registra i due test eseguibili con le sole fixture del Supabase locale
/// (TC_5.3_1 e TC_5.3_2): ERM1 sta in tc_5_3_3_rimborso_rifiutato_test.dart,
/// ERM2 resta non eseguito.
void main() {
  // TC_5.3_1: oltre il limite di annullamento il comando non è disponibile;
  // partita e prenotazione restano confermate e non parte alcun rimborso.
  patrolTest('tc_5_3_1_annullamento_oltre_tempo_limite', ($) async {
    final ScenarioRimborsoQuote scenario = ScenarioRimborsoQuote.nuovo();
    addTearDown(scenario.pulisci);
    addTearDown(() async {
      await $.tester.pumpWidget(const SizedBox.shrink());
    });
    await scenario.preparaTc531();

    // Avvia l'app reale e accede come Organizzatore della partita fittizia.
    await app.main();
    await $.pumpAndSettle();
    expect($(SchermataIniziale), findsOneWidget);
    await $(SchermataIniziale.chiaveAccedi).tap();
    await $(const Key('form_login_email')).waitUntilVisible();
    await $(const Key('form_login_email'))
        .enterText(scenario.emailOrganizzatore);
    await $(const Key('form_login_password'))
        .enterText(scenario.passwordOrganizzatore);
    await $(const Key('form_login_accedi')).tap();
    await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
    expect($(Dashboard), findsOneWidget);

    // Apre «Partite» e seleziona la partita preparata; lo stato Confermata
    // sulla card identifica lo scenario prima di entrare nel dettaglio.
    await $('Partite').tap();
    await $(const Key('dashboard_partite')).waitUntilVisible();
    final Finder cardPartita = find.byKey(
      Key('dashboard_partita_${scenario.partitaId}'),
    );
    await $(cardPartita).waitUntilVisible();
    expect(
      $(find.descendant(of: cardPartita, matching: find.text('CONFERMATA'))),
      findsOneWidget,
    );
    await $(cardPartita).tap();
    await $('Dettaglio partita').waitUntilVisible();
    expect($('Calcetto 5v5'), findsOneWidget);
    expect($('Campo 2 · Centro Sportivo Arechi'), findsOneWidget);

    // Oracolo TCS sulla UI e sul DB: non si può avviare l'annullamento, la
    // partita e lo slot restano confermati e non esistono transazioni rimborso.
    expect($(const Key('dettaglio_partita_annulla')), findsNothing);
    expect(await scenario.statoPartita(), 'Confermata');
    expect(await scenario.statoPrenotazione(), 'confermato');
    expect(await scenario.transazioniRimborso(), isEmpty);
  });

  // TC_5.3_2: la scadenza annulla la partita senza avviare rimborsi quando
  // tutte le quote risultano ancora da versare.
  patrolTest('tc_5_3_2_rimborso_non_avviato_nessuna_quota_versata', ($) async {
    final ScenarioRimborsoQuote scenario = ScenarioRimborsoQuote.nuovo();
    addTearDown(scenario.pulisci);
    await scenario.preparaTc532();

    // L'helper verifica le dieci quote scadute e non versate prima di
    // invocare l'azione server KCK-361 sulla Edge Function locale.
    await scenario.invocaAnnullamentoPerScadenza();

    // La partita Annullata non è raggiungibile dagli elenchi UI: la
    // Dashboard non include partite Annullate e il ticket non consente
    // modifiche a lib/. Si verifica quindi l'oracolo TCS sul database.
    expect(await scenario.statoPartita(), 'Annullata');
    expect(await scenario.transazioniRimborso(), isEmpty);
  });
}
