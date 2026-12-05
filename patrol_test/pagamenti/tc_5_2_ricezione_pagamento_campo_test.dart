// Test di sistema della ricezione del pagamento del campo (RF_PAG_2,
// TC_5.2_1...4 di docs/test/C12_TCS.md §1.5.2), eseguiti con Patrol sull'app
// reale e sul Supabase LOCALE (KCK-338, docs/test/patrol.md).
//
// Scelte del ticket (decisioni dei PM su KCK-338):
// - Ogni test crea i propri dati (Gestore, campo, 10 Giocatori, partita,
//   prenotazione, partecipazioni, quote) con id nuovi e li cancella alla fine
//   (ScenarioRicezionePagamento): nessuna dipendenza dall'ordine.
// - L'evento della TCS ("un partecipante / l'ultimo partecipante ha
//   completato il versamento") si simula portando la quota a `versata` con un
//   UPDATE diretto sul database: questa e' una scelta del piano approvato,
//   non una decisione dei PM. Per l'ultima quota scatta il trigger
//   conferma_partita_dopo_ultimo_versamento (D26); il test presuppone che
//   conferma, accredito e notifiche partano da questo passaggio lato DB, non
//   dal solo webhook. Il test non chiama disponi_accredito ne' altro per far
//   comparire l'accredito.
// - L'esito si osserva come Gestore in «Prenotazioni»
//   (DashboardGestore.accrediti, UI_GES_4), con pull-to-refresh per al massimo
//   30 s in tutti i test; nei negativi l'assenza dell'accredito si verifica
//   alla fine della finestra. Stato di partita/prenotazione e transazioni si
//   leggono anche dal database con il client service_role del test.
// - "Account di pagamento collegato e valido" e' l'id di un account Stripe
//   Connect di TEST del tester (voce KICKLY_TEST_STRIPE_ACCOUNT_ID del config
//   locale, KCK-379) in gestore_campo.id_account_pagamenti. Dopo KCK-379
//   l'ultimo versamento fa chiamare il fornitore: il trigger mette in coda
//   disponi_accredito e la Edge Function pagamenti dispone il transfer. Se la
//   voce manca il seed usa l'id fittizio `acct_test_<id>` e Stripe rifiuta il
//   transfer, quindi TC_5.2_4 fallisce sull'accredito.
// - La notifica di TC_5.2_4 si verifica sulla tabella `notifica`, letta con il
//   client service_role del test, perche' la push FCM non e' osservabile in
//   modo affidabile sul dispositivo e l'app non ha una schermata delle
//   notifiche (i mock-up UI_NOT_* non sono implementati).
// - TC_5.2_3 (errore di comunicazione o accredito rifiutato dal fornitore) NON
//   si automatizza: l'errore di Stripe non e' provocabile dall'interfaccia.
//   Nessun test finto; nella tabella TIRT risulta "non eseguito".
// - Esiti attesi dopo KCK-379: TC_5.2_1, TC_5.2_2 e TC_5.2_4 passano. Il
//   trigger di conferma scrive le notifiche partita_confermata e chiede
//   l'accredito alla Edge Function pagamenti, che per TC_5.2_4 deve essere
//   avviata (functions serve) con i segreti Vault in locale, un account
//   Connect di test e saldo di test disponibile per il transfer (passi in
//   supabase/functions/pagamenti/README.md).
//
// Comando (dalla radice del repo, con il Supabase locale avviato e
// `adb -s <id> reverse tcp:54321 tcp:54321`):
//   patrol test --device <id> -t patrol_test/pagamenti/tc_5_2_ricezione_pagamento_campo_test.dart --dart-define-from-file=$HOME/kickly-test/config.locale.json
// Il config sta fuori dalla repo e contiene SUPABASE_URL, la chiave
// publishable, KICKLY_TEST_SERVICE_ROLE_KEY (chiave service_role locale, da
// `npx supabase@3.2.0 status`) e KICKLY_TEST_STRIPE_ACCOUNT_ID (account
// Connect di test, KCK-379). La chiave service_role non va mai scritta nel
// repository.
//
// Dopo un pull che porta migration nuove serve `npx supabase@3.2.0 db reset`
// prima di lanciare i test: senza la migration KCK-368 (generazione delle
// quote al passaggio a Completa) il seed si ferma con "0 quote generate".
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_ricezione_pagamento_campo.dart';

void main() {
  // TC_5.2_1 (C12_TCS.md), quote non tutte versate (test frame SQP1).
  // Preparazione: partita Completa con 8 quote su 10 versate; Gestore con
  // account di pagamento collegato, cosi' l'unica causa del mancato accredito
  // e' la quota mancante. Evento: un partecipante versa la propria quota
  // (9 su 10).
  // Esito atteso (oracolo TCS): non tutte le quote risultano versate; lo slot
  // non viene confermato e nessun accredito viene disposto al Gestore
  // (UC_PAG_1, A2).
  patrolTest('tc_5_2_1_quote_incomplete_nessuna_conferma_nessun_accredito', (
    $,
  ) async {
    verificaConfigurazioneLocale();
    final scenario = ScenarioRicezionePagamento.nuovo();
    addTearDown(scenario.pulisci);
    await scenario.prepara(accountPagamentiCollegato: true, quoteVersate: 8);

    await apriAccreditiComeGestore($, scenario);
    // Pre-condizione a schermo: prenotazione in attesa, quote in corso.
    expect(rigaMostra('IN ATTESA'), isTrue);
    expect(rigaMostra('Quote in corso'), isTrue);

    // Evento: versamento della nona quota.
    await scenario.versaQuota(scenario.quoteId[8]);
    final quote = await scenario.contaQuote();
    expect(
      (quote.versate, quote.totali),
      (9, 10),
      reason: 'Pre-condizione dopo l\'evento non raggiunta (seed o evento).',
    );

    await attendiFinestra($);

    // Oracolo: la prenotazione dello slot non viene confermata.
    expect(await scenario.statoPartita(), isNot('Confermata'));
    expect(await scenario.statoBlocco(), isNot('confermato'));
    // Oracolo: nessun accredito disposto al Gestore.
    expect(_accreditiCompletati(await scenario.accrediti()), isEmpty);
    expect(rigaMostra('ACCREDITATO'), isFalse);
    expect(totaleAccreditato($), zeroEuro);
  });

  // TC_5.2_2 (C12_TCS.md), account di pagamento del Gestore non collegato
  // (test frame SQP2, SAG1).
  // Preparazione: partita Completa con 9 quote su 10 versate; Gestore
  // registrato senza account di pagamento (id_account_pagamenti NULL).
  // Evento: l'ultimo partecipante versa la propria quota (10 su 10).
  // Si prova il caso "non collegato"; la TCS ammette in alternativa "non
  // abilitato", che qui non si riproduce.
  // Esito atteso (oracolo TCS): il sistema non dispone l'accredito al Gestore.
  // Per D3 (docs/modelli/DECISIONI_RAD.md), senza account collegato
  // l'accredito resta 'in attesa' e si completa al collegamento: quindi si
  // verifica che non ci sia un accredito completato, non che manchi ogni
  // transazione accredito. L'oracolo non parla dello stato della partita,
  // quindi non si controlla.
  patrolTest('tc_5_2_2_account_gestore_non_collegato_nessun_accredito', (
    $,
  ) async {
    verificaConfigurazioneLocale();
    final scenario = ScenarioRicezionePagamento.nuovo();
    addTearDown(scenario.pulisci);
    await scenario.prepara(accountPagamentiCollegato: false, quoteVersate: 9);

    await apriAccreditiComeGestore($, scenario);
    expect(rigaMostra('IN ATTESA'), isTrue);
    expect(rigaMostra('Quote in corso'), isTrue);

    // Evento: versamento dell'ultima quota.
    await scenario.versaQuota(scenario.quoteId[9]);
    final quote = await scenario.contaQuote();
    expect(
      (quote.versate, quote.totali),
      (10, 10),
      reason: 'Pre-condizione dopo l\'evento non raggiunta (seed o evento).',
    );

    await attendiFinestra($);

    // Oracolo: nessun accredito disposto (completato) al Gestore (D3).
    expect(_accreditiCompletati(await scenario.accrediti()), isEmpty);
    expect(rigaMostra('ACCREDITATO'), isFalse);
    expect(totaleAccreditato($), zeroEuro);
  });

  // TC_5.2_3 (C12_TCS.md): non automatizzato, vedi il commento in testa.

  // TC_5.2_4 (C12_TCS.md), accredito confermato (test frame SQP2, SAG2,
  // EAC2).
  // Preparazione: partita Completa con 9 quote su 10 versate; Gestore con
  // account di pagamento collegato (account Connect di test). Evento: l'ultimo
  // partecipante versa la propria quota (10 su 10).
  // Esito atteso (oracolo TCS): partita "Confermata", accredito di € 57,00 al
  // Gestore al netto della commissione del 5%, notifica ai Giocatori e al
  // Gestore che la partita e' confermata (UC_PAG_1, passi 7-8).
  // Tutte le parti dell'oracolo si controllano e le discrepanze si riportano
  // insieme in un solo fail, cosi' il Bug elenca tutto cio' che non torna.
  patrolTest('tc_5_2_4_ultimo_versamento_conferma_accredito_e_notifica', (
    $,
  ) async {
    verificaConfigurazioneLocale();
    final scenario = ScenarioRicezionePagamento.nuovo();
    addTearDown(scenario.pulisci);
    await scenario.prepara(accountPagamentiCollegato: true, quoteVersate: 9);

    await apriAccreditiComeGestore($, scenario);
    expect(rigaMostra('IN ATTESA'), isTrue);
    expect(rigaMostra('Quote in corso'), isTrue);

    // Evento: versamento dell'ultima quota.
    await scenario.versaQuota(scenario.quoteId[9]);
    final quote = await scenario.contaQuote();
    expect(
      (quote.versate, quote.totali),
      (10, 10),
      reason: 'Pre-condizione dopo l\'evento non raggiunta (seed o evento).',
    );

    // Si esce prima dei 30 s solo se accredito (database e schermo) e le 11
    // notifiche ci sono INSIEME: cosi', a backend corretto, una notifica che
    // arriva qualche secondo dopo l'accredito non fa fallire il test. Le
    // discrepanze si raccolgono solo alla fine della finestra.
    await attendiFinestra(
      $,
      esciSe: () async =>
          _accreditoDisposto(await scenario.accrediti(), scenario) &&
          _accreditoVisibile($) &&
          _notificheMancanti(
            await scenario.accountConNotificaConferma(),
            scenario,
          ).isEmpty,
    );

    final List<String> discrepanze = [];

    // 1. Prenotazione dello slot confermata, partita "Confermata".
    final String statoPartita = await scenario.statoPartita();
    if (statoPartita != 'Confermata') {
      discrepanze.add('partita in stato "$statoPartita" invece di Confermata');
    }
    final String statoBlocco = await scenario.statoBlocco();
    if (statoBlocco != 'confermato') {
      discrepanze.add('slot in stato "$statoBlocco" invece di confermato');
    }

    // 2. Accredito di € 57,00 disposto al Gestore (database).
    final accrediti = await scenario.accrediti();
    if (!_accreditoDisposto(accrediti, scenario)) {
      discrepanze.add(
        'nessuna transazione accredito completata di € 57,00 al Gestore '
        '(trovate: $accrediti)',
      );
    }

    // 3. Accredito di € 57,00 visibile al Gestore (UI_GES_4).
    if (!rigaMostra('ACCREDITATO') || !rigaMostra(nettoGestoreTesto)) {
      discrepanze.add(
        'la prenotazione non risulta ACCREDITATO $nettoGestoreTesto '
        'in Prenotazioni e accrediti',
      );
    }
    final String? totale = totaleAccreditato($);
    if (totale != nettoGestoreTesto) {
      discrepanze.add(
        'totale "Accreditato a te" = $totale invece di $nettoGestoreTesto',
      );
    }

    // 4. Notifica "partita confermata" a ogni Giocatore e al Gestore.
    final Set<String> notificati = await scenario.accountConNotificaConferma();
    final List<String> mancanti = _notificheMancanti(notificati, scenario);
    if (mancanti.isNotEmpty) {
      discrepanze.add(
        'notifica partita_confermata assente per: ${mancanti.join(', ')}',
      );
    }

    if (discrepanze.isNotEmpty) {
      fail('TC_5.2_4, oracolo non rispettato:\n- ${discrepanze.join('\n- ')}');
    }
  });
}

/// Oracolo TC_5.2_4, parte 2: esiste una transazione accredito completata di
/// € 57,00 al Gestore della partita.
bool _accreditoDisposto(
  List<Map<String, dynamic>> accrediti,
  ScenarioRicezionePagamento scenario,
) => accrediti.any(
  (a) =>
      a['gestore_campo_id'] == scenario.gestoreId &&
      (a['importo'] as num).toDouble() == nettoGestoreAtteso &&
      a['stato'] == 'completata',
);

/// Oracolo TC_5.2_4, parte 3: la prenotazione risulta ACCREDITATO € 57,00 e
/// il totale "Accreditato a te" e' € 57,00 (UI_GES_4).
bool _accreditoVisibile(PatrolIntegrationTester $) =>
    rigaMostra('ACCREDITATO') &&
    rigaMostra(nettoGestoreTesto) &&
    totaleAccreditato($) == nettoGestoreTesto;

/// Oracolo TC_5.2_4, parte 4: destinatari (Gestore e Giocatori 1-10) senza
/// notifica partita_confermata.
List<String> _notificheMancanti(
  Set<String> notificati,
  ScenarioRicezionePagamento scenario,
) => [
  if (!notificati.contains(scenario.gestoreId)) 'Gestore',
  for (int k = 0; k < scenario.giocatoriId.length; k++)
    if (!notificati.contains(scenario.giocatoriId[k])) 'Giocatore ${k + 1}',
];

/// Transazioni accredito della prenotazione in stato completata, di qualsiasi
/// importo e verso qualsiasi destinatario: nei negativi (TC_5.2_1, TC_5.2_2)
/// non ce ne deve essere nessuna. Gli accrediti in_attesa restano ammessi
/// (D3: senza account collegato l'accredito resta 'in attesa').
List<Map<String, dynamic>> _accreditiCompletati(
  List<Map<String, dynamic>> accrediti,
) => accrediti.where((a) => a['stato'] == 'completata').toList();
