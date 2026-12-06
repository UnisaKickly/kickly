// Test di sistema Patrol per RF_PAG_2 (Ricezione pagamento campo): TC_5.2_3 di
// docs/test/C12_TCS.md §1.5.2, accredito rifiutato dal fornitore esterno.
//
// Backend: Supabase LOCALE con la funzione `pagamenti` e la sandbox Stripe in
// modalita' test, come TC_5.2_1/2/4 (stesso scenario e stessi passi comuni di
// dati_prova_ricezione_pagamento_campo.dart, KCK-338).
//
// Come si produce l'ingresso "Esito fornitore esterno: Errore di comunicazione
// / Accredito rifiutato": il Gestore ha un account di pagamento collegato ma
// con un id che Stripe non conosce (`acct_test_<id>`, anche se il config
// contiene un account Connect vero: accountFittizio). Quando l'ultima quota
// viene versata il server prova il transfer e Stripe lo rifiuta.
//
// Comando (config locale fuori dalla repo; `adb reverse tcp:54321 tcp:54321`):
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_2_3_accredito_rifiutato_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.locale.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_ricezione_pagamento_campo.dart';

void main() {
  // TC_5.2_3 (C12_TCS.md), test frame SQP2, SAG2, EAC1.
  // Preparazione: partita Completa con 9 quote su 10 versate; Gestore con
  // account di pagamento collegato. Evento: l'ultimo partecipante versa la
  // propria quota (10 su 10) e il fornitore rifiuta l'accredito.
  // Esito atteso (oracolo TCS): errore di comunicazione o accredito rifiutato
  // dal fornitore esterno; l'accredito non risulta disposto al Gestore.
  patrolTest('tc_5_2_3_accredito_rifiutato_nessun_accredito', ($) async {
    verificaConfigurazioneLocale();
    final scenario = ScenarioRicezionePagamento.nuovo();
    addTearDown(scenario.pulisci);
    await scenario.prepara(
      accountPagamentiCollegato: true,
      quoteVersate: 9,
      accountFittizio: true,
    );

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

    // Pre-condizione dell'ingresso EAC1: il fornitore rifiuta davvero
    // l'accredito. Un accredito che manca solo perche' la richiesta non e'
    // mai partita non proverebbe nulla, quindi si ripete la stessa richiesta
    // del server (disponi_accredito) e si pretende l'errore del fornitore.
    // Prima si controlla che la partita sia Confermata: senza, la funzione
    // risponderebbe per un altro motivo.
    expect(
      await scenario.statoPartita(),
      'Confermata',
      reason: 'Pre-condizione non raggiunta: la partita non e\' Confermata.',
    );
    final risposta = await scenario.richiediAccredito();
    expect(
      (risposta.stato, risposta.codice),
      (502, 'servizio_pagamento_non_disponibile'),
      reason:
          'Pre-condizione EAC1 non raggiunta: il fornitore non ha rifiutato '
          'l\'accredito (stato ${risposta.stato}, codice ${risposta.codice}).',
    );

    // Oracolo: nessun accredito disposto (completato) al Gestore, ne' nel
    // database ne' a schermo.
    final List<Map<String, dynamic>> completati = (await scenario.accrediti())
        .where((a) => a['stato'] == 'completata')
        .toList();
    expect(
      completati,
      isEmpty,
      reason:
          'Risulta un accredito disposto nonostante il rifiuto: $completati',
    );
    expect(rigaMostra('ACCREDITATO'), isFalse);
    expect(totaleAccreditato($), zeroEuro);
  });
}
