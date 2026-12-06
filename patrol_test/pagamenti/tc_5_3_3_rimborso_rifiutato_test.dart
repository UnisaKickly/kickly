// Test di sistema Patrol per RF_PAG_3 (Rimborso quote): TC_5.3_3 di
// docs/test/C12_TCS.md §1.5.3, errore di comunicazione o rimborso rifiutato dal
// fornitore esterno. Usa la fixture di dati_prova_rimborso_quote.dart (KCK-339)
// sul Supabase locale con la funzione `pagamenti` e la sandbox Stripe in
// modalita' test.
//
// Come si produce l'ingresso "Esito fornitore esterno: Errore di
// comunicazione / Rimborso rifiutato": le 9 quote versate puntano a una
// Checkout Session Stripe che non esiste, quindi Stripe non trova il pagamento
// da rimborsare e il rimborso non puo' avvenire.
//
// TC_5.3_4 (rimborso confermato) non e' in questo file: richiede pagamenti
// Stripe davvero eseguiti (vedi il commento di tc_5_3_rimborso_quote_test.dart).
//
// Comando (config locale fuori dalla repo; `adb reverse tcp:54321 tcp:54321`):
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_3_3_rimborso_rifiutato_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.locale.json
import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import 'dati_prova_rimborso_quote.dart';

void main() {
  // TC_5.3_3 (C12_TCS.md), test frame CAP2, PQV2, ERM1.
  // Preparazione: partita Completa con quote gia' versate ed e' scaduto il
  // termine di pagamento. Evento: il sistema rileva l'annullamento per
  // scadenza (9 quote da € 6,00, totale € 54,00) e invia la richiesta di
  // rimborso al fornitore, che risponde con errore o rifiuto.
  // Esito atteso (oracolo TCS): le quote versate non risultano rimborsate.
  patrolTest('tc_5_3_3_rimborso_rifiutato_quote_non_rimborsate', ($) async {
    final ScenarioRimborsoQuote scenario = ScenarioRimborsoQuote.nuovo();
    addTearDown(scenario.pulisci);
    await scenario.preparaTc533();

    final Map<String, dynamic> risposta = await scenario
        .invocaAnnullamentoPerScadenzaTc533();

    // Pre-condizioni dopo l'evento (non oracolo): il giro e' avvenuto, la
    // partita e' stata annullata per scadenza e il server ha avuto almeno un
    // errore nel rimborso. Con la sessione inesistente l'errore e' la lettura
    // della sessione su Stripe (404): il rimborso non puo' partire. Il
    // conteggio e' di tutto il giro (puo' includere partite di altre prove),
    // quindi la prova che le NOSTRE quote non sono state rimborsate e'
    // l'oracolo qui sotto, specifico della partita.
    expect(risposta['esito'], 'giro_completato');
    expect(
      await scenario.statoPartita(),
      'Annullata',
      reason: 'Pre-condizione non raggiunta: la partita non e\' Annullata.',
    );
    expect(
      (risposta['partite_con_errore'] as num).toInt(),
      greaterThanOrEqualTo(1),
      reason:
          'Pre-condizione ERM1 non raggiunta: il rimborso non e\' stato '
          'rifiutato dal fornitore (risposta: $risposta).',
    );

    // Oracolo: nessuna delle 9 quote versate risulta rimborsata.
    expect(await scenario.transazioniRimborso(), isEmpty);
    final List<String> stati = await scenario.statiQuote();
    expect(
      stati.where((s) => s == 'versata').length,
      9,
      reason: 'Le 9 quote versate devono restare versate: $stati',
    );
    expect(stati.where((s) => s == 'rimborsata'), isEmpty);
  });
}
