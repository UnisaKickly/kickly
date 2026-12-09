// Dati di prova, seed e passi comuni dei test di sistema della ricezione del
// pagamento del campo (RF_PAG_2, TC_5.2_1, TC_5.2_2, TC_5.2_3, TC_5.2_4 di
// docs/test/C12_TCS.md §1.5.2) e degli esiti di pagamento della quota
// (RF_PAG_1, TC_5.1_5, TC_5.1_6, TC_5.1_7), eseguiti con Patrol (KCK-338,
// KCK-337).
//
// Backend: Supabase LOCALE (decisione dei PM su KCK-338). Il seed usa la
// chiave service_role, che sta SOLO nel config locale fuori dalla repo
// (~/kickly-test/config.locale.json, voce KICKLY_TEST_SERVICE_ROLE_KEY)
// letto con --dart-define-from-file, e serve SOLO a questo setup: l'app non
// la usa mai (usa la chiave publishable dello stesso config). La chiave e'
// compilata nell'APK di test sul telefono: e' accettabile perche' e' la
// chiave del Supabase locale; per
// questo verificaConfigurazioneLocale rifiuta qualsiasi URL che non sia il
// backend locale, cosi' il seed non puo' mai scrivere sul progetto online.
//
// Tutti i dati sono fittizi (l'unica eccezione e' l'id dell'account Connect di
// test, vedi idAccountStripeTest): email sul dominio riservato `.test`,
// password di prova, id generati dal database a ogni esecuzione (nessuna
// dipendenza dall'ordine dei test). Dalla TCS vengono partita (Calcetto 5 vs
// 5), struttura e campo (Centro Sportivo Arechi, Campo 2), tariffa
// (€ 60,00), numero di quote (10) e netto Gestore (€ 57,00 al 5% di
// commissione).
//
// Evento della TCS (versamento di una quota): e' una scelta del piano
// approvato di KCK-338, non una decisione dei PM. Il test porta la quota a
// `versata` con un UPDATE diretto sul database, senza passare dal webhook
// Stripe. Presuppone quindi che conferma della partita, accredito e notifiche
// partano dal passaggio della quota a `versata` lato DB (trigger
// conferma_partita_dopo_ultimo_versamento, D26), non dal solo webhook.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show
        AdminUserAttributes,
        AuthClientOptions,
        FunctionException,
        SupabaseClient;

/// URL del backend, dallo stesso config dell'app
/// (--dart-define-from-file=~/kickly-test/config.locale.json).
const String urlSupabase = String.fromEnvironment('SUPABASE_URL');

/// Chiave service_role del Supabase locale (da `npx supabase@3.2.0 status`),
/// letta dal config fuori dalla repo (voce KICKLY_TEST_SERVICE_ROLE_KEY di
/// ~/kickly-test/config.locale.json): mai nel repository.
const String chiaveServiceRole = String.fromEnvironment(
  'KICKLY_TEST_SERVICE_ROLE_KEY',
);

/// Id di un account Stripe Connect di TEST del tester (voce
/// KICKLY_TEST_STRIPE_ACCOUNT_ID del config locale fuori dalla repo,
/// decisione dei PM su KCK-379): serve perche' l'accredito di TC_5.2_4 parte
/// davvero verso Stripe. Non e' un segreto, ma e' personale e non va nella
/// repo. Se manca, il seed usa l'id fittizio `acct_test_<id>`.
const String idAccountStripeTest = String.fromEnvironment(
  'KICKLY_TEST_STRIPE_ACCOUNT_ID',
);

/// Password fittizia degli account creati dal seed.
const String passwordProva = 'KicklyProva2026!';

/// Struttura e campo della TCS ("Centro Sportivo Arechi, Campo 2").
const String nomeCampo = 'Campo 2';
const String ubicazioneCampo = 'Centro Sportivo Arechi';

/// Tariffa del campo della TCS (€ 60,00): con uno slot di un'ora il costo
/// concordato e' 60,00, la quota individuale 6,00 e il netto Gestore 57,00
/// (li calcola il trigger trg_calcola_importi_prenotazione, commissione 5%).
const double tariffaOraria = 60;

/// Numero di partecipanti e di quote della TCS ("10 su 10"), 5 vs 5.
const int numeroPartecipanti = 10;

/// Netto Gestore atteso dalla TCS (TC_5.2_4), come testo e come numero.
const double nettoGestoreAtteso = 57;

/// Quota individuale attesa: € 60,00 / 10 partecipanti.
const double quotaIndividualeAttesa = 6;
const String nettoGestoreTesto = '€ 57,00';
const String zeroEuro = '€ 0,00';

/// Finestra entro cui si osserva l'esito dopo l'evento (uguale per i tre
/// test: nei negativi l'assenza dell'accredito si verifica alla fine) e
/// intervallo tra due pull-to-refresh.
const Duration finestraAttesa = Duration(seconds: 30);
const Duration intervalloAggiornamento = Duration(seconds: 5);

/// Chiavi dei widget usati dai test (FormLogin di UI_7 e DashboardGestore).
const Key chiaveEmail = Key('form_login_email');
const Key chiavePassword = Key('form_login_password');
const Key chiaveAccedi = Key('form_login_accedi');
const Key chiaveTotaleAccreditato = Key('dashboard_gestore_totale_accreditato');

/// Titolo della sezione Prenotazioni e accrediti (UI_GES_4).
const String titoloAccrediti = 'Prenotazioni e accrediti';

/// Fa fallire subito il test se manca la configurazione o se l'URL non e' il
/// Supabase locale: la chiave service_role non deve mai raggiungere il
/// progetto online del team.
void verificaConfigurazioneLocale() {
  if (urlSupabase.isEmpty || chiaveServiceRole.isEmpty) {
    fail(
      'Configurazione mancante: il config locale fuori dalla repo '
      '(~/kickly-test/config.locale.json) deve contenere SUPABASE_URL e '
      'KICKLY_TEST_SERVICE_ROLE_KEY (chiave service_role da '
      '`npx supabase@3.2.0 status`); lancia patrol test con '
      '--dart-define-from-file=\$HOME/kickly-test/config.locale.json '
      '(vedi il commento del file di test).',
    );
  }
  final Uri? uri = Uri.tryParse(urlSupabase);
  if (uri == null ||
      !(uri.host == '127.0.0.1' || uri.host == 'localhost') ||
      uri.port != 54321) {
    fail(
      'SUPABASE_URL deve essere il backend locale (http://127.0.0.1:54321, '
      'raggiunto con adb reverse): questi test usano la chiave service_role.',
    );
  }
}

/// Dati di una partita della TCS creati sul backend locale per un solo test:
/// Gestore, campo, 10 Giocatori, partita, prenotazione, partecipazioni e
/// quote. Ogni istanza usa id ed email nuovi, quindi i test non dipendono
/// dall'ordine di esecuzione; [pulisci] rimuove tutto alla fine.
class ScenarioRicezionePagamento {
  ScenarioRicezionePagamento._(this._client, this._idEsecuzione);

  /// Crea lo scenario con un client service_role usato solo dal setup.
  factory ScenarioRicezionePagamento.nuovo() {
    final SupabaseClient client = SupabaseClient(
      urlSupabase,
      chiaveServiceRole,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final String id =
        '${DateTime.now().microsecondsSinceEpoch}'
        '${Random().nextInt(1 << 20)}';
    return ScenarioRicezionePagamento._(client, id);
  }

  final SupabaseClient _client;
  final String _idEsecuzione;
  final List<String> _utentiCreati = [];

  late final String gestoreId;
  late final String emailGestore;
  late final List<String> giocatoriId;
  late final String campoId;
  late final String partitaId;
  late final String prenotazioneId;

  /// Quote della partita nell'ordine dei Giocatori (organizzatore per primo).
  late final List<String> quoteId;

  /// Account di Gestore e Giocatori della partita (destinatari della notifica
  /// di TC_5.2_4).
  List<String> get accountPartita => [gestoreId, ...giocatoriId];

  /// Porta il backend nella pre-condizione della TCS: partita Completa con
  /// [quoteVersate] quote su 10 gia' versate.
  ///
  /// Con [accountPagamentiCollegato] il Gestore ha come id di account di
  /// pagamento [idAccountStripeTest], un account Connect di test reale
  /// ("collegato e valido"): dopo KCK-379 l'ultimo versamento fa partire un
  /// transfer Stripe verso quell'account. Se la voce manca nel config si usa
  /// l'id FITTIZIO `acct_test_<id>`, con cui Stripe rifiuta il transfer.
  /// Senza [accountPagamentiCollegato] l'id e' NULL ("non collegato",
  /// TC_5.2_2).
  ///
  /// Con [accountFittizio] si usa sempre l'id inesistente `acct_test_<id>`,
  /// anche se il config contiene un account Connect vero: e' l'ingresso
  /// "accredito rifiutato dal fornitore" di TC_5.2_3 (Stripe non conosce
  /// l'account di destinazione e rifiuta il transfer).
  Future<void> prepara({
    required bool accountPagamentiCollegato,
    required int quoteVersate,
    bool accountFittizio = false,
  }) async {
    // 1-2: Gestore e 10 Giocatori con onboarding completato (come in
    // docs/test/patrol.md: ruolo, specializzazione, fine onboarding).
    emailGestore = 'gestore.$_idEsecuzione@kickly.test';
    gestoreId = await _creaUtente(emailGestore, 'Gestore', 'Prova');
    await _completaOnboarding(gestoreId, 'GestoreCampo', 'gestore_campo', {
      'id_account_pagamenti': accountPagamentiCollegato
          ? (idAccountStripeTest.isNotEmpty && !accountFittizio
                ? idAccountStripeTest
                : 'acct_test_$_idEsecuzione')
          : null,
    });
    giocatoriId = [];
    for (int k = 1; k <= numeroPartecipanti; k++) {
      final String id = await _creaUtente(
        'giocatore$k.$_idEsecuzione@kickly.test',
        'Giocatore',
        'Prova $k',
      );
      await _completaOnboarding(id, 'Giocatore', 'giocatore', {
        'ruolo_preferito_in_campo': 'Centrocampista',
        'piede_dominante': 'Destro',
      });
      giocatoriId.add(id);
    }

    // 4: campo della TCS, del Gestore appena creato.
    campoId =
        (await _client
                .from('campo')
                .insert({
                  'gestore_campo_id': gestoreId,
                  'nome': nomeCampo,
                  'ubicazione': ubicazioneCampo,
                  'tariffa_oraria': tariffaOraria,
                  'orari_disponibilita': 'lun-dom 09:00-23:00',
                  'tipologia': '5v5',
                })
                .select('id')
                .single())['id']
            as String;

    // 5: partita 5 vs 5 tra 7 giorni (il termine delle quote non scade
    // durante il test), organizzata dal Giocatore 1. Il trigger
    // trg_crea_partecipazione_organizzatore crea la sua partecipazione.
    final DateTime inizio = DateTime.now().toUtc().add(const Duration(days: 7));
    final DateTime inizioSlot = DateTime.utc(
      inizio.year,
      inizio.month,
      inizio.day,
      inizio.hour,
      inizio.minute,
    );
    partitaId =
        (await _client
                .from('partita')
                .insert({
                  'giocatore_id': giocatoriId.first,
                  'data_ora': inizioSlot.toIso8601String(),
                  'tipologia': '5v5',
                  'privacy': 'pubblica',
                  'num_partecipanti_richiesti': numeroPartecipanti,
                  'stato': 'Aperta',
                })
                .select('id')
                .single())['id']
            as String;

    // 6: prenotazione di un'ora (intervallo in UTC, come lo legge
    // GestionePartitaControl); importi e scadenza li calcola il trigger.
    prenotazioneId =
        (await _client
                .from('prenotazione')
                .insert({
                  'partita_id': partitaId,
                  'campo_id': campoId,
                  'intervallo':
                      '${_minuto(inizioSlot)}/'
                      '${_minuto(inizioSlot.add(const Duration(hours: 1)))}',
                  'stato_blocco': 'bloccato',
                  'costo_concordato': 0,
                  'quota_individuale': 0,
                  'commissione': 0,
                  'netto_gestore': 0,
                })
                .select('id')
                .single())['id']
            as String;

    // 7: partecipazioni confermate degli altri 9 Giocatori.
    await _client.from('partecipazione').insert([
      for (final String id in giocatoriId.skip(1))
        {
          'giocatore_id': id,
          'partita_id': partitaId,
          'risposta_stato': 'confermata',
          'data_risposta': DateTime.now().toUtc().toIso8601String(),
        },
    ]);

    // 8: la partita passa a Completa; il trigger KCK-368 genera le 10 quote
    // da_versare da 6,00.
    await _client
        .from('partita')
        .update({'stato': 'Completa'})
        .eq('id', partitaId);
    quoteId = await _quoteNellOrdineDeiGiocatori();
    if (quoteId.length != numeroPartecipanti) {
      throw StateError(
        'Seed non valido: ${quoteId.length} quote generate invece di '
        '$numeroPartecipanti.',
      );
    }

    // Controllo della pre-condizione sugli importi della TCS: netto Gestore
    // € 57,00 e ogni quota € 6,00 (calcolati dai trigger, non dal test).
    final double netto =
        ((await _client
                    .from('prenotazione')
                    .select('netto_gestore')
                    .eq('id', prenotazioneId)
                    .single())['netto_gestore']
                as num)
            .toDouble();
    if (netto != nettoGestoreAtteso) {
      throw StateError(
        'Seed non valido: netto_gestore $netto invece di $nettoGestoreAtteso.',
      );
    }
    final List<Map<String, dynamic>> importi = await _client
        .from('quota')
        .select('importo')
        .inFilter('id', quoteId);
    final Iterable<double> importiErrati = importi
        .map((q) => (q['importo'] as num).toDouble())
        .where((i) => i != quotaIndividualeAttesa);
    if (importi.length != numeroPartecipanti || importiErrati.isNotEmpty) {
      throw StateError(
        'Seed non valido: importi delle quote diversi da '
        '$quotaIndividualeAttesa (${importiErrati.toList()}).',
      );
    }

    // 9: quote gia' versate prima dell'evento.
    for (final String id in quoteId.take(quoteVersate)) {
      await versaQuota(id);
    }
  }

  /// Simula lato server il versamento di una quota con un UPDATE diretto
  /// (scelta del piano approvato di KCK-338, non una decisione dei PM): la
  /// quota passa a `versata` e, se e' l'ultima, scatta il trigger
  /// conferma_partita_dopo_ultimo_versamento (D26). Il test presuppone che
  /// conferma, accredito e notifiche partano da questo passaggio lato DB, non
  /// dal solo webhook Stripe, che qui non viene invocato.
  Future<void> versaQuota(String quotaId) async {
    await _client
        .from('quota')
        .update({'stato_versamento': 'versata'})
        .eq('id', quotaId);
  }

  /// Quote versate e quote totali della partita (controllo della
  /// pre-condizione dopo l'evento, non oracolo).
  Future<({int versate, int totali})> contaQuote() async {
    final List<Map<String, dynamic>> righe = await _client
        .from('quota')
        .select('stato_versamento')
        .inFilter('id', quoteId);
    return (
      versate: righe.where((r) => r['stato_versamento'] == 'versata').length,
      totali: righe.length,
    );
  }

  /// Stato attuale della partita.
  Future<String> statoPartita() async =>
      (await _client
              .from('partita')
              .select('stato')
              .eq('id', partitaId)
              .single())['stato']
          as String;

  /// Stato attuale del blocco dello slot.
  Future<String> statoBlocco() async =>
      (await _client
              .from('prenotazione')
              .select('stato_blocco')
              .eq('id', prenotazioneId)
              .single())['stato_blocco']
          as String;

  /// Transazioni di tipo accredito legate alla prenotazione.
  Future<List<Map<String, dynamic>>> accrediti() async => _client
      .from('transazione')
      .select('gestore_campo_id, importo, stato')
      .eq('prenotazione_id', prenotazioneId)
      .eq('tipo', 'accredito');

  /// Email con cui fa il login il Giocatore numero [numero] (da 1 a 10): il
  /// primo e' l'organizzatore, l'ultimo ha l'ultima quota da versare.
  String emailGiocatore(int numero) =>
      'giocatore$numero.$_idEsecuzione@kickly.test';

  /// Stato di versamento della quota [quotaId] (`da_versare`, `versata`...).
  Future<String> statoQuota(String quotaId) async =>
      (await _client
              .from('quota')
              .select('stato_versamento')
              .eq('id', quotaId)
              .single())['stato_versamento']
          as String;

  /// Termine di versamento della quota [quotaId] (usato come pre-condizione:
  /// il pagamento e' possibile solo a termine non scaduto).
  Future<DateTime> termineQuota(String quotaId) async => DateTime.parse(
    (await _client
            .from('quota')
            .select('termine_versamento')
            .eq('id', quotaId)
            .single())['termine_versamento']
        as String,
  ).toUtc();

  /// Transazioni di tipo pagamento della quota [quotaId] (id, stato e id della
  /// Checkout Session su Stripe, in `riferimento_esterno`).
  Future<List<Map<String, dynamic>>> pagamentiDellaQuota(
    String quotaId,
  ) async => _client
      .from('transazione')
      .select('id, stato, riferimento_esterno')
      .eq('quota_id', quotaId)
      .eq('tipo', 'pagamento');

  /// Chiede alla funzione `pagamenti`, come fa il trigger di conferma con la
  /// chiave service_role, di disporre l'accredito della prenotazione, e
  /// restituisce stato HTTP e codice d'errore della risposta (codice nullo se
  /// l'accredito e' stato disposto). Serve a TC_5.2_3 per verificare che il
  /// fornitore rifiuti davvero il transfer: un accredito che non compare solo
  /// perche' la richiesta non e' mai partita non proverebbe nulla.
  Future<({int stato, String? codice})> richiediAccredito() async {
    try {
      await _client.functions.invoke(
        'pagamenti',
        body: {
          'azione': 'disponi_accredito',
          'prenotazione_id': prenotazioneId,
        },
        headers: {'Authorization': 'Bearer $chiaveServiceRole'},
      );
      return (stato: 200, codice: null);
    } on FunctionException catch (errore) {
      final Object? dettagli = errore.details;
      return (
        stato: errore.status,
        codice: dettagli is Map ? dettagli['codice'] as String? : null,
      );
    }
  }

  /// Account della partita (Gestore e Giocatori) che hanno ricevuto una
  /// notifica di tipo partita_confermata.
  Future<Set<String>> accountConNotificaConferma() async {
    final List<Map<String, dynamic>> righe = await _client
        .from('notifica')
        .select('account_id')
        .eq('tipo', 'partita_confermata')
        .inFilter('account_id', accountPartita);
    return {for (final r in righe) r['account_id'] as String};
  }

  /// Cancella gli utenti creati; la cascata rimuove account, campo, partita,
  /// prenotazione, partecipazioni, quote e notifiche. Le eventuali righe di
  /// `transazione` restano, con prenotazione_id e gestore_campo_id a NULL
  /// (FK ON DELETE SET NULL). Un errore non fa fallire il test: gli id sono
  /// unici, quindi i dati rimasti non rompono la ripetibilita'.
  Future<void> pulisci() async {
    // I pagamenti creati dai test di KCK-337 (transazioni legate alle quote)
    // altrimenti resterebbero con quota_id NULL dopo la cascata.
    try {
      await _client.from('transazione').delete().inFilter('quota_id', quoteId);
    } on Object catch (errore) {
      debugPrint('AVVISO pulizia KCK-337: transazioni non eliminate: $errore');
    }
    for (final String id in _utentiCreati) {
      try {
        await _client.auth.admin.deleteUser(id);
      } on Object catch (errore) {
        debugPrint(
          'AVVISO pulizia KCK-338: utente $id non cancellato: $errore',
        );
      }
    }
    await _client.dispose();
  }

  /// Crea un utente confermato; il trigger on_auth_user_created crea la riga
  /// di `account` dai metadati.
  Future<String> _creaUtente(String email, String nome, String cognome) async {
    final risposta = await _client.auth.admin.createUser(
      AdminUserAttributes(
        email: email,
        password: passwordProva,
        emailConfirm: true,
        userMetadata: {'nome': nome, 'cognome': cognome, 'eta': 30},
      ),
    );
    final String id = risposta.user!.id;
    _utentiCreati.add(id);
    return id;
  }

  /// Ruolo, specializzazione e fine onboarding, nell'ordine imposto dai
  /// trigger account_ruolo_definitivo e *_ruolo_coerente (D11).
  Future<void> _completaOnboarding(
    String id,
    String ruolo,
    String tabellaSpecializzazione,
    Map<String, dynamic> datiSpecializzazione,
  ) async {
    await _client.from('account').update({'ruolo_account': ruolo}).eq('id', id);
    await _client.from(tabellaSpecializzazione).insert({
      'account_id': id,
      ...datiSpecializzazione,
    });
    await _client
        .from('account')
        .update({'stato_onboarding': 'completato'})
        .eq('id', id);
  }

  /// Id delle quote ordinati come [giocatoriId].
  Future<List<String>> _quoteNellOrdineDeiGiocatori() async {
    final List<Map<String, dynamic>> partecipazioni = await _client
        .from('partecipazione')
        .select('id, giocatore_id, quota(id)')
        .eq('partita_id', partitaId);
    final Map<String, String> quotaPerGiocatore = {};
    for (final p in partecipazioni) {
      final dynamic quota = p['quota'];
      final Map<String, dynamic>? riga = quota is List
          ? (quota.isEmpty ? null : quota.first as Map<String, dynamic>)
          : quota as Map<String, dynamic>?;
      if (riga != null) {
        quotaPerGiocatore[p['giocatore_id'] as String] = riga['id'] as String;
      }
    }
    return [
      for (final String g in giocatoriId)
        if (quotaPerGiocatore[g] != null) quotaPerGiocatore[g]!,
    ];
  }

  /// Data e ora al minuto nel formato di Prenotazione.intervallo.
  static String _minuto(DateTime t) => t.toIso8601String().substring(0, 16);
}

/// Avvia l'app reale, fa il login con il Gestore dello scenario e apre
/// «Prenotazioni» (DashboardGestore.accrediti, UI_GES_4).
/// Flusso: FormLogin -> AutenticazioneControl -> AccountRepository; poi
/// DashboardGestore -> GestionePartitaControl.visualizzaPrenotazioniGestore e
/// GestioneTransazioniControl.riepilogoAccrediti.
Future<void> apriAccreditiComeGestore(
  PatrolIntegrationTester $,
  ScenarioRicezionePagamento scenario,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(chiaveEmail).waitUntilVisible();
  await $(chiaveEmail).enterText(scenario.emailGestore);
  await $(chiavePassword).enterText(passwordProva);
  await $(chiaveAccedi).tap();

  await $(BottomNavigationBar).$('Prenotazioni').waitUntilVisible();
  await $(BottomNavigationBar).$('Prenotazioni').tap();
  await $(titoloAccrediti).waitUntilVisible();
  await $(rigaPrenotazione()).waitUntilVisible();
}

/// Riga della prenotazione dello scenario in UI_GES_4 (titolo
/// "giorno e ora · Campo 2"; ogni test ha un Gestore nuovo con un solo campo).
Finder rigaPrenotazione() => find.ancestor(
  of: find.textContaining('· $nomeCampo'),
  matching: find.byType(ListTile),
);

/// Vero se la riga della prenotazione contiene un testo che include
/// [testo] (etichetta, importo o dettaglio).
bool rigaMostra(String testo) => find
    .descendant(of: rigaPrenotazione(), matching: find.textContaining(testo))
    .evaluate()
    .isNotEmpty;

/// Testo del totale "Accreditato a te" di UI_GES_4.
String? totaleAccreditato(PatrolIntegrationTester $) =>
    $.tester.widget<Text>(find.byKey(chiaveTotaleAccreditato)).data;

/// Pull-to-refresh della sezione Prenotazioni e accrediti.
Future<void> aggiornaAccrediti(PatrolIntegrationTester $) async {
  await $.tester.fling(find.text(titoloAccrediti), const Offset(0, 400), 1000);
  await $.pump();
  await Future<void>.delayed(const Duration(seconds: 2));
  await $.pumpAndSettle();
}

/// Osserva la schermata con pull-to-refresh ripetuti per [finestraAttesa].
/// Se [esciSe] diventa vero si esce prima (TC_5.2_4, solo quando l'oracolo e'
/// soddisfatto per intero); senza, la finestra si attende tutta (TC_5.2_1 e
/// TC_5.2_2: l'assenza dell'accredito si verifica alla fine).
Future<void> attendiFinestra(
  PatrolIntegrationTester $, {
  Future<bool> Function()? esciSe,
}) async {
  final Stopwatch tempo = Stopwatch()..start();
  while (tempo.elapsed < finestraAttesa) {
    await Future<void>.delayed(intervalloAggiornamento);
    await aggiornaAccrediti($);
    if (esciSe != null && await esciSe()) return;
  }
}
