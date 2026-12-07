// Dati di prova e passi comuni dei test di sistema del rimborso quote
// (RF_PAG_3, TC_5.3_1, TC_5.3_2 e TC_5.3_3 di docs/test/C12_TCS.md §1.5.3),
// eseguiti con Patrol sul Supabase locale (KCK-339).
//
// Il client service_role serve solo a creare, controllare e cancellare le
// fixture e a invocare l'azione server KCK-361. La chiave viene letta dal
// config locale fuori dalla repo; l'app usa invece la chiave pubblica.
// verificaConfigurazioneLocale rifiuta backend diversi da localhost:54321,
// così la chiave service_role non può raggiungere il progetto online.
//
// Le fixture usano account sul dominio riservato .test e identificativi
// generati a ogni esecuzione. Ogni test crea il proprio scenario e lo rimuove
// in pulisci(), senza dipendere dall'ordine di esecuzione.
import 'dart:math';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AdminUserAttributes, AuthClientOptions, Supabase, SupabaseClient;

/// Indirizzo dell'istanza Supabase letto dal config passato con
/// --dart-define-from-file.
const String urlSupabase = String.fromEnvironment('SUPABASE_URL');

/// Chiave service_role del Supabase locale, letta dal config esterno alla repo.
const String chiaveServiceRole = String.fromEnvironment(
  'KICKLY_TEST_SERVICE_ROLE_KEY',
);

/// Password fittizia assegnata agli account creati per i test.
const String passwordProva = 'KicklyProva2026!';

/// Nome del campo indicato negli scenari della TCS.
const String nomeCampo = 'Campo 2';

/// Ubicazione del campo indicata negli scenari della TCS.
const String ubicazioneCampo = 'Centro Sportivo Arechi';

/// Tariffa fittizia del campo usata per generare quote coerenti da € 6,00.
const double tariffaOraria = 60;

/// Numero di partecipazioni e quote previsti dalla TCS.
const int numeroPartecipanti = 10;

/// Importo individuale atteso per ciascuna quota della partita 5 vs 5.
const double quotaIndividualeAttesa = 6;

/// Verifica la configurazione e blocca esplicitamente qualunque backend remoto.
void verificaConfigurazioneLocale() {
  if (urlSupabase.isEmpty || chiaveServiceRole.isEmpty) {
    fail(
      'Configurazione mancante: il config locale fuori dalla repo deve '
      'contenere SUPABASE_URL e KICKLY_TEST_SERVICE_ROLE_KEY '
      '(chiave service_role da `npx supabase@3.2.0 status`); lancia '
      'patrol test con --dart-define-from-file=<config-locale>.',
    );
  }
  final Uri? uri = Uri.tryParse(urlSupabase);
  if (uri == null ||
      !(uri.host == '127.0.0.1' || uri.host == 'localhost') ||
      uri.port != 54321) {
    fail(
      'SUPABASE_URL deve puntare al backend locale '
      '(http://127.0.0.1:54321 o http://localhost:54321): '
      'queste fixture usano la chiave service_role.',
    );
  }
}

/// Scenario isolato per i test di rimborso; crea i dati fittizi e li elimina
/// al termine, così ogni esecuzione resta ripetibile e indipendente.
class ScenarioRimborsoQuote {
  /// Costruttore privato: gli scenari si creano solo dopo aver validato la
  /// configurazione locale e inizializzato il client service_role.
  ScenarioRimborsoQuote._(this._client, this._idEsecuzione);

  /// Crea un nuovo scenario con client service_role limitato al backend locale.
  factory ScenarioRimborsoQuote.nuovo() {
    verificaConfigurazioneLocale();
    final SupabaseClient client = SupabaseClient(
      urlSupabase,
      chiaveServiceRole,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final String idEsecuzione =
        '${DateTime.now().microsecondsSinceEpoch}'
        '${Random().nextInt(1 << 20)}';
    return ScenarioRimborsoQuote._(client, idEsecuzione);
  }

  /// Client privilegiato usato esclusivamente da fixture e verifiche DB.
  final SupabaseClient _client;

  /// Suffisso univoco per gli account e i riferimenti esterni fittizi.
  final String _idEsecuzione;

  /// Identificativi degli utenti creati, usati per rimuovere le fixture.
  final List<String> _utentiCreati = [];

  /// Indica se la preparazione della fixture è già stata completata.
  bool _preparato = false;

  /// Indica se la pulizia è già stata eseguita.
  bool _pulito = false;

  /// Identificativo del Gestore proprietario del campo fittizio.
  late String gestoreId;

  /// Identificativo del Giocatore Organizzatore e account usato per il login.
  late String organizzatoreId;

  /// Email fittizia dell'Organizzatore da usare nella UI.
  late String emailOrganizzatore;

  /// Password fittizia dell'Organizzatore, passata al login UI.
  String get passwordOrganizzatore => passwordProva;

  /// Identificativi dei dieci Giocatori, con l'Organizzatore in prima posizione.
  late List<String> giocatoriId;

  /// Identificativo del campo fittizio Centro Sportivo Arechi, Campo 2.
  late String campoId;

  /// Identificativo della partita specifica per questo scenario.
  late String partitaId;

  /// Identificativo della Prenotazione associata alla partita.
  late String prenotazioneId;

  /// Identificativi delle quote ordinati come [giocatoriId]; vuoto prima
  /// della preparazione, così la pulizia può essere invocata anche prima.
  List<String> quoteId = <String>[];

  /// Prepara TC_5.3_1: partita confermata con inizio entro le prossime 24 ore,
  /// tutte le quote pagate e prenotazione confermata.
  Future<void> preparaTc531() async {
    await _preparaBase(inizioDopo: const Duration(hours: 6));
    await _registraPagamentiEConfermaPartita();
    _preparato = true;
  }

  /// Prepara TC_5.3_2: partita Completa, dieci quote non versate e termine
  /// già scaduto; verifica la precondizione prima che il server venga invocato.
  Future<void> preparaTc532() async {
    await _preparaBase(inizioDopo: const Duration(days: 7));
    await _client
        .from('quota')
        .update({
          'termine_versamento': DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
        })
        .inFilter('id', quoteId);
    await verificaPrecondizioneTc532();
    _preparato = true;
  }

  /// Invoca l'azione server KCK-361 solo dopo aver verificato la precondizione
  /// TCS di TC_5.3_2 sul database.
  Future<Map<String, dynamic>> invocaAnnullamentoPerScadenza() async {
    await verificaPrecondizioneTc532();
    final risposta = await _client.functions.invoke(
      'pagamenti',
      body: {'azione': 'annulla_per_scadenza'},
      headers: {'Authorization': 'Bearer $chiaveServiceRole'},
    );
    if (risposta.data is! Map) {
      throw StateError(
        'Risposta non valida da pagamenti: atteso un oggetto JSON.',
      );
    }
    return Map<String, dynamic>.from(risposta.data as Map);
  }

  /// Prepara TC_5.3_3: partita Completa con 9 quote versate (9 x € 6,00 =
  /// € 54,00) e la decima da versare con termine scaduto, cosi' il server
  /// annulla la partita e prova a rimborsare le 9 quote.
  ///
  /// I 9 pagamenti sono transazioni `completata` che puntano a una Checkout
  /// Session Stripe INESISTENTE (`cs_test_inesistente_...`): e' l'ingresso
  /// "errore di comunicazione / rimborso rifiutato" della TCS, perche' Stripe
  /// non trova il pagamento da rimborsare e il rimborso non puo' avvenire.
  Future<void> preparaTc533() async {
    await _preparaBase(inizioDopo: const Duration(days: 7));
    final List<String> versate = quoteId.take(9).toList();
    await _client.from('transazione').insert([
      for (int indice = 0; indice < versate.length; indice++)
        {
          'quota_id': versate[indice],
          'tipo': 'pagamento',
          'importo': quotaIndividualeAttesa,
          'stato': 'completata',
          'data_esito': DateTime.now().toUtc().toIso8601String(),
          'riferimento_esterno': 'cs_test_inesistente_${_idEsecuzione}_$indice',
        },
    ]);
    for (final String id in versate) {
      await _client
          .from('quota')
          .update({'stato_versamento': 'versata'})
          .eq('id', id);
    }
    await _client
        .from('quota')
        .update({
          'termine_versamento': DateTime.now()
              .toUtc()
              .subtract(const Duration(minutes: 1))
              .toIso8601String(),
        })
        .eq('id', quoteId.last);
    await verificaPrecondizioneTc533();
    _preparato = true;
  }

  /// Verifica la pre-condizione della TCS di TC_5.3_3: partita Completa,
  /// 9 quote versate per € 54,00, una quota da versare con termine scaduto e
  /// nessun rimborso ancora registrato.
  Future<void> verificaPrecondizioneTc533() async {
    final String stato = await statoPartita();
    final List<Map<String, dynamic>> righe = await _client
        .from('quota')
        .select('stato_versamento, termine_versamento, importo')
        .inFilter('id', quoteId);
    final List<Map<String, dynamic>> versate = righe
        .where((r) => r['stato_versamento'] == 'versata')
        .toList();
    final List<Map<String, dynamic>> daVersare = righe
        .where((r) => r['stato_versamento'] == 'da_versare')
        .toList();
    final double totaleVersato = versate.fold<double>(
      0,
      (somma, r) => somma + (r['importo'] as num).toDouble(),
    );
    final bool unaScaduta =
        daVersare.length == 1 &&
        !DateTime.parse(daVersare.single['termine_versamento'] as String)
            .toUtc()
            .isAfter(DateTime.now().toUtc());
    final List<Map<String, dynamic>> rimborsi = await transazioniRimborso();
    if (stato != 'Completa' ||
        versate.length != 9 ||
        totaleVersato != 54 ||
        !unaScaduta ||
        rimborsi.isNotEmpty) {
      throw StateError(
        'Precondizione TC_5.3_3 non raggiunta: stato=$stato, '
        'versate=${versate.length} (€ $totaleVersato), '
        'unaDaVersareScaduta=$unaScaduta, rimborsi=${rimborsi.length}.',
      );
    }
  }

  /// Invoca l'azione server KCK-361 dopo la pre-condizione di TC_5.3_3 e
  /// restituisce la risposta della funzione (`partite_con_errore` conta le
  /// partite per cui il rimborso non e' riuscito).
  Future<Map<String, dynamic>> invocaAnnullamentoPerScadenzaTc533() async {
    await verificaPrecondizioneTc533();
    final risposta = await _client.functions.invoke(
      'pagamenti',
      body: {'azione': 'annulla_per_scadenza'},
      headers: {'Authorization': 'Bearer $chiaveServiceRole'},
    );
    if (risposta.data is! Map) {
      throw StateError(
        'Risposta non valida da pagamenti: atteso un oggetto JSON.',
      );
    }
    return Map<String, dynamic>.from(risposta.data as Map);
  }

  /// Stato di versamento di ogni quota della partita, nell'ordine dei
  /// Giocatori (`versata`, `rimborsata`, `da_versare`...).
  Future<List<String>> statiQuote() async {
    final List<Map<String, dynamic>> righe = await _client
        .from('quota')
        .select('id, stato_versamento')
        .inFilter('id', quoteId);
    final Map<String, String> perId = {
      for (final r in righe) r['id'] as String: r['stato_versamento'] as String,
    };
    return [for (final String id in quoteId) perId[id]!];
  }

  /// Verifica che la partita sia Completa, tutte le dieci quote siano non
  /// versate e scadute e non esistano rimborsi prima di invocare KCK-361.
  Future<void> verificaPrecondizioneTc532() async {
    if (!_preparato && quoteId.isEmpty) {
      throw StateError('La fixture TC_5.3_2 non è stata preparata.');
    }
    final String stato = await statoPartita();
    final List<Map<String, dynamic>> quote = await _client
        .from('quota')
        .select('stato_versamento, termine_versamento')
        .inFilter('id', quoteId);
    final DateTime adesso = DateTime.now().toUtc();
    final bool tutteNonVersate =
        quote.length == numeroPartecipanti &&
        quote.every((Map<String, dynamic> quota) {
          final DateTime termine = DateTime.parse(
            quota['termine_versamento'] as String,
          ).toUtc();
          return quota['stato_versamento'] == 'da_versare' &&
              !termine.isAfter(adesso);
        });
    final List<Map<String, dynamic>> rimborsi = await transazioniRimborso();
    if (stato != 'Completa' || !tutteNonVersate || rimborsi.isNotEmpty) {
      throw StateError(
        'Precondizione TC_5.3_2 non raggiunta: '
        'stato=$stato, quote=${quote.length}, '
        'tutteNonVersate=$tutteNonVersate, rimborsi=${rimborsi.length}.',
      );
    }
  }

  /// Restituisce lo stato corrente della partita per verificare gli oracoli.
  Future<String> statoPartita() async {
    final Map<String, dynamic> riga = await _client
        .from('partita')
        .select('stato')
        .eq('id', partitaId)
        .single();
    return riga['stato'] as String;
  }

  /// Restituisce lo stato del blocco dello slot della Prenotazione.
  Future<String> statoPrenotazione() async {
    final Map<String, dynamic> riga = await _client
        .from('prenotazione')
        .select('stato_blocco')
        .eq('id', prenotazioneId)
        .single();
    return riga['stato_blocco'] as String;
  }

  /// Legge le transazioni di rimborso associate alle quote della partita.
  Future<List<Map<String, dynamic>>> transazioniRimborso() async {
    if (quoteId.isEmpty) return <Map<String, dynamic>>[];
    return _client
        .from('transazione')
        .select('id, quota_id, importo, stato, riferimento_esterno')
        .eq('tipo', 'rimborso')
        .inFilter('quota_id', quoteId);
  }

  /// Rimuove transazioni e utenti fittizi; chiamate ripetute non ripetono
  /// la pulizia e gli errori non vengono nascosti.
  Future<void> pulisci() async {
    if (_pulito) return;
    try {
      try {
        await Supabase.instance.client.auth.signOut();
      } on Object catch (errore) {
        debugPrint('AVVISO pulizia KCK-339: sessione app non chiusa: $errore');
      }
      if (quoteId.isNotEmpty) {
        try {
          await _client
              .from('transazione')
              .delete()
              .inFilter('quota_id', quoteId);
        } on Object catch (errore) {
          debugPrint(
            'AVVISO pulizia KCK-339: transazioni delle quote non eliminate: '
            '$errore',
          );
        }
      }
      for (final String id in _utentiCreati) {
        try {
          await _client.auth.admin.deleteUser(id);
        } on Object catch (errore) {
          debugPrint(
            'AVVISO pulizia KCK-339: utente $id non cancellato: $errore',
          );
        }
      }
    } finally {
      await _client.dispose();
      _pulito = true;
    }
  }

  /// Crea account, campo, partita, prenotazione e dieci partecipazioni;
  /// il passaggio a Completa genera le quote tramite il trigger KCK-368.
  Future<void> _preparaBase({required Duration inizioDopo}) async {
    if (_preparato || quoteId.isNotEmpty) {
      throw StateError('Lo scenario KCK-339 è già stato preparato.');
    }
    gestoreId = await _creaUtente(
      email: 'gestore.$_idEsecuzione@kickly.test',
      nome: 'Gestore',
      cognome: 'Prova',
      ruolo: 'GestoreCampo',
    );
    await _client.from('gestore_campo').insert({'account_id': gestoreId});

    giocatoriId = <String>[];
    for (int indice = 1; indice <= numeroPartecipanti; indice++) {
      final String email = 'giocatore$indice.$_idEsecuzione@kickly.test';
      final String id = await _creaUtente(
        email: email,
        nome: indice == 1 ? 'Organizzatore' : 'Giocatore',
        cognome: 'Prova $indice',
        ruolo: 'Giocatore',
      );
      await _client.from('giocatore').insert({
        'account_id': id,
        'ruolo_preferito_in_campo': 'Centrocampista',
        'piede_dominante': 'Destro',
      });
      await _client
          .from('account')
          .update({'stato_onboarding': 'completato'})
          .eq('id', id);
      giocatoriId.add(id);
    }
    organizzatoreId = giocatoriId.first;
    emailOrganizzatore = 'giocatore1.$_idEsecuzione@kickly.test';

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

    final DateTime inizio = DateTime.now().toUtc().add(inizioDopo);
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
                  'giocatore_id': organizzatoreId,
                  'data_ora': inizioSlot.toIso8601String(),
                  'tipologia': '5v5',
                  'privacy': 'pubblica',
                  'num_partecipanti_richiesti': numeroPartecipanti,
                  'stato': 'Aperta',
                })
                .select('id')
                .single())['id']
            as String;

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
                  'scadenza_blocco': DateTime.now()
                      .toUtc()
                      .add(const Duration(minutes: 10))
                      .toIso8601String(),
                  'costo_concordato': 0,
                  'quota_individuale': 0,
                  'commissione': 0,
                  'netto_gestore': 0,
                })
                .select('id')
                .single())['id']
            as String;

    await _client.from('partecipazione').insert([
      for (final String giocatoreId in giocatoriId.skip(1))
        {
          'giocatore_id': giocatoreId,
          'partita_id': partitaId,
          'risposta_stato': 'confermata',
          'data_risposta': DateTime.now().toUtc().toIso8601String(),
        },
    ]);
    await _client
        .from('partita')
        .update({'stato': 'Completa'})
        .eq('id', partitaId);

    quoteId = await _quoteNellOrdineDeiGiocatori();
    if (quoteId.length != numeroPartecipanti) {
      throw StateError(
        'Fixture KCK-339 non valida: generate ${quoteId.length} quote '
        'invece di $numeroPartecipanti.',
      );
    }
    final List<Map<String, dynamic>> importi = await _client
        .from('quota')
        .select('importo')
        .inFilter('id', quoteId);
    if (importi.length != numeroPartecipanti ||
        importi.any(
          (Map<String, dynamic> quota) =>
              (quota['importo'] as num).toDouble() != quotaIndividualeAttesa,
        )) {
      throw StateError(
        'Fixture KCK-339 non valida: le quote non risultano di '
        '€ ${quotaIndividualeAttesa.toStringAsFixed(2)}.',
      );
    }
  }

  /// Registra pagamenti fittizi coerenti con le quote e porta la partita allo
  /// stato Confermata tramite il trigger server KCK-317.
  Future<void> _registraPagamentiEConfermaPartita() async {
    final List<Map<String, dynamic>> quote = await _client
        .from('quota')
        .select('id, importo')
        .inFilter('id', quoteId);
    await _client.from('transazione').insert([
      for (int indice = 0; indice < quote.length; indice++)
        {
          'quota_id': quote[indice]['id'],
          'tipo': 'pagamento',
          'importo': quote[indice]['importo'],
          'stato': 'completata',
          'data_esito': DateTime.now().toUtc().toIso8601String(),
          'riferimento_esterno': 'checkout_test_${_idEsecuzione}_$indice',
        },
    ]);
    for (final String id in quoteId) {
      await _client
          .from('quota')
          .update({'stato_versamento': 'versata'})
          .eq('id', id);
    }
    final String stato = await statoPartita();
    final String slot = await statoPrenotazione();
    if (stato != 'Confermata' || slot != 'confermato') {
      throw StateError(
        'Fixture TC_5.3_1 non valida: partita=$stato, prenotazione=$slot.',
      );
    }
  }

  /// Crea un utente Auth fittizio e completa il ruolo del suo Account.
  Future<String> _creaUtente({
    required String email,
    required String nome,
    required String cognome,
    required String ruolo,
  }) async {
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
    await _client.from('account').update({'ruolo_account': ruolo}).eq('id', id);
    return id;
  }

  /// Restituisce le quote nell'ordine dei Giocatori per mantenere coerenti
  /// gli aggiornamenti di stato e le transazioni del test.
  Future<List<String>> _quoteNellOrdineDeiGiocatori() async {
    final List<Map<String, dynamic>> partecipazioni = await _client
        .from('partecipazione')
        .select('id, giocatore_id, quota(id)')
        .eq('partita_id', partitaId);
    final Map<String, String> quotaPerGiocatore = <String, String>{};
    for (final Map<String, dynamic> partecipazione in partecipazioni) {
      final dynamic quota = partecipazione['quota'];
      final Map<String, dynamic>? riga = quota is List
          ? (quota.isEmpty ? null : quota.first as Map<String, dynamic>)
          : quota as Map<String, dynamic>?;
      if (riga != null) {
        quotaPerGiocatore[partecipazione['giocatore_id'] as String] =
            riga['id'] as String;
      }
    }
    return [
      for (final String giocatoreId in giocatoriId)
        if (quotaPerGiocatore[giocatoreId] != null)
          quotaPerGiocatore[giocatoreId]!,
    ];
  }

  /// Formatta l'estremo di uno slot nel formato ISO al minuto richiesto dal DB.
  static String _minuto(DateTime dataOra) =>
      dataOra.toIso8601String().substring(0, 16);
}
