// Test di sistema Patrol per RF_PAG_1 (Pagamento quota), esiti del fornitore
// esterno: TC_5.1_5 (pagamento rifiutato), TC_5.1_6 (esito non pervenuto) e
// TC_5.1_7 (pagamento confermato) di docs/test/C12_TCS.md §1.5.1.
//
// Backend: Supabase LOCALE con la funzione `pagamenti` in esecuzione e la
// sandbox Stripe in modalita' test (come TC_5.2 e docs/test/patrol.md). Lo
// scenario e' quello di dati_prova_ricezione_pagamento_campo.dart: partita
// Completa, 7 quote su 10 gia' versate (3 mancanti), il Giocatore numero 10
// versa l'ultima quota con un termine di versamento ancora aperto.
//
// Come si produce l'esito del fornitore (ingresso "Esito fornitore esterno"
// della TCS), senza guidare la pagina di Checkout che si apre nel browser:
// - TC_5.1_7 e TC_5.1_5: l'app crea una vera Checkout Session sulla sandbox e
//   apre il browser; il test non paga, ma consegna alla funzione l'evento che
//   Stripe manderebbe (`checkout.session.completed` oppure
//   `checkout.session.async_payment_failed`), firmato con il segreto del
//   webhook (firma_webhook_stripe.dart), e riporta l'app in primo piano.
// - TC_5.1_6: interruzione di rete, con la modalita' aereo come TC_3.1_7.
//
// Gli esiti attesi vengono da UC_PAG_1 e dagli oracoli della TCS, non dal
// comportamento dell'app. Come in TC_5.2_4, le discrepanze si raccolgono e si
// riportano insieme in un solo fail, cosi' il Bug elenca tutto cio' che non
// torna.
//
// Comando (config locale fuori dalla repo, con KICKLY_TEST_SERVICE_ROLE_KEY e
// KICKLY_TEST_STRIPE_WEBHOOK_SECRET; `adb reverse tcp:54321 tcp:54321`):
//   patrol test --device emulator-5554 \
//     -t patrol_test/pagamenti/tc_5_1_5_7_esito_pagamento_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.locale.json
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_ricezione_pagamento_campo.dart';
import 'firma_webhook_stripe.dart';

/// Segreto con cui la funzione `pagamenti` verifica la firma del webhook
/// (voce KICKLY_TEST_STRIPE_WEBHOOK_SECRET del config locale; lo stesso valore
/// di STRIPE_WEBHOOK_SECRET nell'env della funzione).
const String segretoWebhook = String.fromEnvironment(
  'KICKLY_TEST_STRIPE_WEBHOOK_SECRET',
);

/// Chiave del bottone della Dashboard Giocatore (dopo il login).
const Key _chiaveDashboardGiocatore = Key('dashboard_card_giocatore');

/// Giocatore che versa la quota (l'ultimo: ha la quota ancora da versare) e
/// numero di quote gia' versate prima dell'evento (TCS: 3 mancanti su 10).
const int _numeroGiocatorePagante = 10;
const int _quoteGiaVersate = 7;
const int _quoteMancantiPrima = 3;

/// Tempo massimo per le attese di una schermata dopo un evento.
const Duration _attesaMassima = Duration(seconds: 40);

void main() {
  // TC_5.1_5 (C12_TCS.md), pagamento rifiutato dal fornitore esterno (test
  // frame SPP2, SQG2, VTP2, COP2, ETP1).
  // Preparazione: Giocatore sul riepilogo del pagamento, partita Completa
  // 10 su 10, quota da versare (€ 6,00), termine futuro.
  // Evento: «Conferma e paga»; il fornitore rifiuta il pagamento.
  // Esito atteso (oracolo TCS, UC_PAG_1 E1, UI_PAG_4): il sistema segnala il
  // mancato addebito, lascia la quota non versata e consente un nuovo
  // tentativo entro il termine.
  patrolTest('tc_5_1_5_pagamento_rifiutato_quota_non_versata', ($) async {
    final _Preparazione prep = await _preparaScenario();
    final List<String> discrepanze = [];
    final String? quoteMancantiErrate = await _accediEApriRiepilogo(
      $,
      prep.scenario,
    );
    if (quoteMancantiErrate != null) discrepanze.add(quoteMancantiErrate);

    await $('Conferma e paga').tap(settlePolicy: SettlePolicy.noSettle);
    final String sessione = await _attendiSessioneCheckout(prep);

    // Evento: il fornitore comunica che il pagamento non e' andato a buon fine.
    await _consegnaEvento(
      tipo: 'checkout.session.async_payment_failed',
      sessione: sessione,
      quotaId: prep.quotaId,
      pagata: false,
    );
    expect(
      (await prep.scenario.pagamentiDellaQuota(prep.quotaId)).single['stato'],
      'fallita',
      reason:
          'Pre-condizione dopo l\'evento non raggiunta: la funzione non ha '
          'registrato il pagamento come fallito.',
    );
    await _tornaNellApp($);

    // UI_PAG_4: la schermata di esito negativo compare e segnala il mancato
    // addebito.
    final bool esitoNegativo = await _attendi(
      $,
      () => find.text('Pagamento non riuscito').evaluate().isNotEmpty,
    );
    if (!esitoNegativo) {
      discrepanze.add('non compare la schermata di esito negativo (UI_PAG_4)');
    } else if (!_testoContiene('addebit')) {
      discrepanze.add(
        'la schermata di esito non segnala il mancato addebito '
        '(mostra: ${_testiVisibili()})',
      );
    }

    // La quota resta da versare.
    final String statoQuota = await prep.scenario.statoQuota(prep.quotaId);
    if (statoQuota != 'da_versare') {
      discrepanze.add('quota in stato "$statoQuota" invece di da_versare');
    }

    // Nuovo tentativo possibile entro il termine: tornando alla partita il
    // comando di pagamento e' di nuovo disponibile.
    if (esitoNegativo) {
      await $('Torna alla partita').tap();
      await $(const ValueKey('dettaglio_partita_squadra')).waitUntilVisible();
      if (find.text('Paga la quota').evaluate().isEmpty) {
        discrepanze.add(
          'tornando alla partita non c\'e\' il comando per ritentare il '
          'pagamento',
        );
      }
    }

    if (discrepanze.isNotEmpty) {
      fail('TC_5.1_5, oracolo non rispettato:\n- ${discrepanze.join('\n- ')}');
    }
  });

  // TC_5.1_6 (C12_TCS.md), esito del pagamento non pervenuto (test frame
  // SPP2, SQG2, VTP2, COP2, ETP2).
  // Preparazione: come TC_5.1_5. Evento: «Conferma e paga» con la rete
  // interrotta (modalita' aereo).
  // Esito atteso (oracolo TCS, UC_PAG_1 E2): il sistema lascia la quota non
  // versata, non registra alcun addebito e invita il Giocatore a verificare
  // prima di ripetere l'operazione.
  patrolTest('tc_5_1_6_esito_non_pervenuto_quota_non_versata', ($) async {
    final _Preparazione prep = await _preparaScenario();
    final List<String> discrepanze = [];
    final String? quoteMancantiErrate = await _accediEApriRiepilogo(
      $,
      prep.scenario,
    );
    if (quoteMancantiErrate != null) discrepanze.add(quoteMancantiErrate);

    // La rete cade subito prima della conferma. Le verifiche sul database
    // si fanno a rete ripristinata: il client di prova usa la stessa rete.
    await $.platform.mobile.enableAirplaneMode();
    try {
      await $('Conferma e paga').tap();
      // Oracolo: il sistema invita a verificare prima di ripetere. La TCS e
      // UC_PAG_1 E2 non fissano le parole (nessun mock-up copre E2): basta un
      // testo a schermo che inviti a «verificare».
      final bool invito = await _attendi($, () => _testoContiene('verific'));
      if (!invito) {
        discrepanze.add(
          'a schermo non c\'e\' nessun invito a verificare l\'esito prima di '
          'ripetere (mostra: ${_testiVisibili()})',
        );
      }
    } finally {
      await $.platform.mobile.disableAirplaneMode();
    }

    // Quota non versata e nessun addebito registrato.
    final String statoQuota = await _conRiprova(
      () => prep.scenario.statoQuota(prep.quotaId),
    );
    if (statoQuota != 'da_versare') {
      discrepanze.add('quota in stato "$statoQuota" invece di da_versare');
    }
    final List<Map<String, dynamic>> pagamenti = await _conRiprova(
      () => prep.scenario.pagamentiDellaQuota(prep.quotaId),
    );
    if (pagamenti.any((p) => p['stato'] == 'completata')) {
      discrepanze.add('risulta un addebito completato: $pagamenti');
    }

    if (discrepanze.isNotEmpty) {
      fail('TC_5.1_6, oracolo non rispettato:\n- ${discrepanze.join('\n- ')}');
    }
  });

  // TC_5.1_7 (C12_TCS.md), pagamento autorizzato e confermato (test frame
  // SPP2, SQG2, VTP2, COP2, ETP3).
  // Preparazione: come TC_5.1_5, con 3 quote ancora mancanti.
  // Evento: «Conferma e paga»; il fornitore autorizza e conferma.
  // Esito atteso (oracolo TCS, UC_PAG_1 passo 6, UI_PAG_3): il sistema
  // registra la quota come versata, aggiorna le quote mancanti da 3 a 2 e
  // mostra la conferma dell'avvenuto versamento.
  patrolTest('tc_5_1_7_pagamento_confermato_quota_versata', ($) async {
    final _Preparazione prep = await _preparaScenario();
    final List<String> discrepanze = [];
    final String? quoteMancantiErrate = await _accediEApriRiepilogo(
      $,
      prep.scenario,
    );
    if (quoteMancantiErrate != null) discrepanze.add(quoteMancantiErrate);

    await $('Conferma e paga').tap(settlePolicy: SettlePolicy.noSettle);
    final String sessione = await _attendiSessioneCheckout(prep);

    // Evento: il fornitore comunica che il pagamento e' stato pagato.
    await _consegnaEvento(
      tipo: 'checkout.session.completed',
      sessione: sessione,
      quotaId: prep.quotaId,
      pagata: true,
    );
    await _tornaNellApp($);

    // UI_PAG_3: conferma dell'avvenuto versamento, con 2 quote mancanti.
    final bool conferma = await _attendi(
      $,
      () => find.text('Quota versata').evaluate().isNotEmpty,
    );
    if (!conferma) {
      discrepanze.add(
        'non compare la conferma del versamento (UI_PAG_3); '
        'mostra: ${_testiVisibili()}',
      );
    } else if (!_testoCorrisponde(RegExp('Mancano ancora (2|due) quot'))) {
      // UI_PAG_3 scrive il numero a parole («due»), l'app lo scrive in cifre:
      // l'oracolo e' "quote mancanti da 3 a 2", non la grafia.
      discrepanze.add(
        'le quote mancanti non risultano 2 (mostra: ${_testiVisibili()})',
      );
    }

    // La quota risulta versata e il pagamento completato.
    final String statoQuota = await prep.scenario.statoQuota(prep.quotaId);
    if (statoQuota != 'versata') {
      discrepanze.add('quota in stato "$statoQuota" invece di versata');
    }
    final List<Map<String, dynamic>> pagamenti = await prep.scenario
        .pagamentiDellaQuota(prep.quotaId);
    if (!pagamenti.any((p) => p['stato'] == 'completata')) {
      discrepanze.add('nessun pagamento completato registrato: $pagamenti');
    }
    final quote = await prep.scenario.contaQuote();
    if (quote.versate != _quoteGiaVersate + 1) {
      discrepanze.add(
        'quote versate ${quote.versate} invece di ${_quoteGiaVersate + 1}',
      );
    }

    if (discrepanze.isNotEmpty) {
      fail('TC_5.1_7, oracolo non rispettato:\n- ${discrepanze.join('\n- ')}');
    }
  });
}

/// Scenario preparato e id della quota del Giocatore che paga.
typedef _Preparazione = ({ScenarioRicezionePagamento scenario, String quotaId});

/// Prepara sul backend locale la pre-condizione della TCS e la verifica.
Future<_Preparazione> _preparaScenario() async {
  verificaConfigurazioneLocale();
  if (segretoWebhook.isEmpty) {
    fail(
      'Configurazione mancante: il config locale deve contenere '
      'KICKLY_TEST_STRIPE_WEBHOOK_SECRET (lo stesso valore di '
      'STRIPE_WEBHOOK_SECRET nell\'env della funzione `pagamenti`).',
    );
  }
  final ScenarioRicezionePagamento scenario =
      ScenarioRicezionePagamento.nuovo();
  addTearDown(scenario.pulisci);
  await scenario.prepara(
    accountPagamentiCollegato: true,
    quoteVersate: _quoteGiaVersate,
  );

  // Pre-condizione della TCS: partita Completa, quota da versare con termine
  // futuro, 3 quote mancanti.
  final String quotaId = scenario.quoteId[_numeroGiocatorePagante - 1];
  final String statoPartita = await scenario.statoPartita();
  final String statoQuota = await scenario.statoQuota(quotaId);
  final DateTime termine = await scenario.termineQuota(quotaId);
  final quote = await scenario.contaQuote();
  if (statoPartita != 'Completa' ||
      statoQuota != 'da_versare' ||
      !termine.isAfter(DateTime.now().toUtc()) ||
      quote.totali - quote.versate != _quoteMancantiPrima) {
    fail(
      'Pre-condizione della TCS non raggiunta (seed): partita $statoPartita, '
      'quota $statoQuota, termine $termine, quote versate '
      '${quote.versate} su ${quote.totali}.',
    );
  }
  return (scenario: scenario, quotaId: quotaId);
}

/// Avvia l'app, accede come Giocatore pagante e apre il riepilogo del
/// pagamento (UI_PAG_2) dal dettaglio della partita.
Future<String?> _accediEApriRiepilogo(
  PatrolIntegrationTester $,
  ScenarioRicezionePagamento scenario,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(chiaveEmail).waitUntilVisible();
  await $(chiaveEmail)
      .enterText(scenario.emailGiocatore(_numeroGiocatorePagante));
  await $(chiavePassword).enterText(passwordProva);
  await $(chiaveAccedi).tap();
  await $(_chiaveDashboardGiocatore).waitUntilVisible();

  await $('Partite').tap();
  final Finder cardPartita = find.byKey(
    Key('dashboard_partita_${scenario.partitaId}'),
  );
  await $(cardPartita).waitUntilVisible();
  await $(cardPartita).tap();
  await $(const ValueKey('dettaglio_partita_squadra')).waitUntilVisible();
  await $('Paga la quota').waitUntilVisible();
  await $('Paga la quota').tap();
  await $('Conferma e paga').waitUntilVisible();

  // Dati del riepilogo secondo la TCS: quota da € 6,00 e 3 quote mancanti.
  expect($('€ 6,00'), findsWidgets);
  // Il numero delle quote mancanti arriva da una lettura sul backend dopo che
  // il riepilogo e' gia' a schermo (nel frattempo l'app mostra «—»): si attende
  // che compaia invece di leggerlo subito. Se non e' 3 non si ferma il test:
  // lo scenario sul DB e' gia' verificato (3 da versare) e il valore errato e'
  // un difetto dell'app da riportare insieme agli altri esiti.
  final bool numeroCorretto = await _attendi(
    $,
    () => _valoreQuoteMancanti() == '$_quoteMancantiPrima',
  );
  if (numeroCorretto) return null;
  return 'il riepilogo (UI_PAG_2) mostra '
      '${_valoreQuoteMancanti() ?? 'nessun valore'} quote mancanti invece '
      'di $_quoteMancantiPrima';
}

/// Testo mostrato accanto a «Quote ancora mancanti» nel riepilogo, oppure
/// `null` se la riga non e' a schermo.
String? _valoreQuoteMancanti() {
  final Iterable<Element> etichette = find
      .text('Quote ancora mancanti')
      .evaluate();
  if (etichette.isEmpty) return null;
  final Finder riga = find
      .ancestor(
        of: find.text('Quote ancora mancanti'),
        matching: find.byType(Row),
      )
      .first;
  final List<String> testi = find
      .descendant(of: riga, matching: find.byType(Text))
      .evaluate()
      .map((Element e) => (e.widget as Text).data ?? '')
      .where((String t) => t != 'Quote ancora mancanti')
      .toList();
  return testi.isEmpty ? null : testi.join(' ');
}

/// Attende che la funzione abbia creato la Checkout Session della quota e ne
/// restituisce l'id (nel `riferimento_esterno` della transazione).
Future<String> _attendiSessioneCheckout(_Preparazione prep) async {
  final Stopwatch tempo = Stopwatch()..start();
  while (tempo.elapsed < _attesaMassima) {
    final List<Map<String, dynamic>> pagamenti = await prep.scenario
        .pagamentiDellaQuota(prep.quotaId);
    if (pagamenti.isNotEmpty) {
      return pagamenti.first['riferimento_esterno'] as String;
    }
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  fail(
    'Pre-condizione dopo l\'evento non raggiunta: la funzione `pagamenti` non '
    'ha creato la Checkout Session (controlla che sia in esecuzione, che '
    'STRIPE_SECRET_KEY sia una chiave sk_test_ e che la rete della sandbox '
    'sia raggiungibile).',
  );
}

/// Consegna alla funzione un evento Stripe firmato e pretende che lo accetti.
Future<void> _consegnaEvento({
  required String tipo,
  required String sessione,
  required String quotaId,
  required bool pagata,
}) async {
  final int stato = await inviaWebhookStripe(
    urlSupabase: urlSupabase,
    chiaveApi: chiaveServiceRole,
    segreto: segretoWebhook,
    evento: eventoCheckoutStripe(
      tipo: tipo,
      sessioneId: sessione,
      quotaId: quotaId,
      pagata: pagata,
    ),
  );
  expect(
    stato,
    200,
    reason:
        'Pre-condizione dopo l\'evento non raggiunta: la funzione ha '
        'risposto $stato al webhook firmato (segreto diverso da quello della '
        'funzione?).',
  );
}

/// Dopo l'apertura del browser riporta l'app in primo piano: al rientro
/// l'app rilegge la quota (UC_PAG_1, passo 6).
Future<void> _tornaNellApp(PatrolIntegrationTester $) async {
  await $.platform.mobile.pressHome();
  await $.platform.mobile.openApp();
  await $.pump();
}

/// Attende fino a [_attesaMassima] che [condizione] diventi vera, mostrando i
/// frame; restituisce se e' diventata vera.
Future<bool> _attendi(
  PatrolIntegrationTester $,
  bool Function() condizione,
) async {
  final Stopwatch tempo = Stopwatch()..start();
  while (tempo.elapsed < _attesaMassima) {
    await $.pump();
    if (condizione()) return true;
    await Future<void>.delayed(const Duration(seconds: 1));
  }
  return condizione();
}

/// Vero se a schermo c'e' un testo che contiene [frammento] (senza badare alle
/// maiuscole).
bool _testoContiene(String frammento) => find
    .byWidgetPredicate(
      (Widget w) =>
          w is Text &&
          (w.data ?? '').toLowerCase().contains(frammento.toLowerCase()),
    )
    .evaluate()
    .isNotEmpty;

/// Vero se a schermo c'e' un testo che corrisponde a [modello].
bool _testoCorrisponde(RegExp modello) => find
    .byWidgetPredicate(
      (Widget w) => w is Text && modello.hasMatch(w.data ?? ''),
    )
    .evaluate()
    .isNotEmpty;

/// Testi a schermo, per spiegare nel fail che cosa si vedeva invece.
String _testiVisibili() => find
    .byType(Text)
    .evaluate()
    .map((Element e) => (e.widget as Text).data)
    .whereType<String>()
    .where((String t) => t.length > 3)
    .take(12)
    .join(' | ');

/// Ripete [operazione] qualche volta: dopo la modalita' aereo la rete torna
/// disponibile con qualche secondo di ritardo.
Future<T> _conRiprova<T>(Future<T> Function() operazione) async {
  Object? ultimoErrore;
  for (int tentativo = 0; tentativo < 5; tentativo++) {
    try {
      return await operazione();
    } on Object catch (errore) {
      ultimoErrore = errore;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
  throw StateError('Operazione non riuscita dopo 5 tentativi: $ultimoErrore');
}
