// Test di sistema Patrol di RF_PAR_2 (KCK-334): TC_3.2_1, 3.2_4, 3.2_5, 3.2_6.
//
// TC_3.2_2 e TC_3.2_3 non sono automatizzati: la pre-condizione e' un Giocatore
// non iscritto che apre il dettaglio di una partita Conclusa o Completa, ma la
// UI non offre questo percorso (la sezione Partite mostra le partite proprie e
// le pubbliche con posti liberi). Limite di navigazione, vedi KCK-380; stessa
// scelta di TC_4.1_3 in KCK-336.
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AdminUserAttributes, AuthClientOptions, SupabaseClient;

/// Password non reale usata soltanto dagli account creati nel backend locale.
const String passwordProvaRsvp = 'KicklyProva2026!';

const String _urlSupabase = String.fromEnvironment('SUPABASE_URL');
const String _chiaveServiceRole = String.fromEnvironment(
  'KICKLY_TEST_SERVICE_ROLE_KEY',
);

/// Rifiuta ogni configurazione non locale prima che la service role possa
/// essere usata: il setup non deve mai scrivere sul progetto condiviso online.
void verificaConfigurazioneLocaleRsvp() {
  if (_urlSupabase.isEmpty || _chiaveServiceRole.isEmpty) {
    throw StateError(
      'Config locale mancante: config.json deve fornire SUPABASE_URL e '
      'KICKLY_TEST_SERVICE_ROLE_KEY, da passare con '
      '--dart-define-from-file=config.json.',
    );
  }

  final Uri? uri = Uri.tryParse(_urlSupabase);
  const Set<String> hostLocali = {'127.0.0.1', 'localhost', '10.0.2.2'};
  if (uri == null || !hostLocali.contains(uri.host) || uri.port != 54321) {
    throw StateError(
      'I test RSVP usano la service role: SUPABASE_URL deve puntare '
      'all\u2019istanza Supabase locale sulla porta 54321.',
    );
  }
}

/// Partita fittizia con le pre-condizioni di un solo TC di RF_PAR_2.
///
/// Ogni test crea account e partita nuovi (nessuna dipendenza dall'ordine di
/// esecuzione e nessuno stato residuo tra due lanci); [pulisci] li elimina
/// anche se la preparazione si e' interrotta a meta'.
class ScenarioRsvp {
  /// Inizializza lo scenario con il client di setup e un suffisso univoco.
  ScenarioRsvp._(this._client, this._suffisso);

  /// Crea un client di setup service role destinato solo al Supabase locale.
  factory ScenarioRsvp.nuovo() {
    verificaConfigurazioneLocaleRsvp();
    final SupabaseClient client = SupabaseClient(
      _urlSupabase,
      _chiaveServiceRole,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final String suffisso =
        '${DateTime.now().microsecondsSinceEpoch}'
        '${Random().nextInt(1 << 20)}';
    return ScenarioRsvp._(client, suffisso);
  }

  final SupabaseClient _client;
  final String _suffisso;
  final List<String> _utentiCreati = [];

  /// Email fittizia del Giocatore che esegue il test.
  String get emailGiocatore => _email('giocatore');

  /// Identificativo della partita fittizia (chiave della card in lista).
  late final String idPartita;

  /// Crea Giocatore, organizzatore, partecipanti e partita del TC.
  ///
  /// [confermati] e' il numero di partecipazioni confermate della partita,
  /// organizzatore compreso (la partecipazione dell'organizzatore la crea il
  /// trigger del database); [giocatoreIscritto] dice se il Giocatore del test
  /// e' tra i confermati, contato in [confermati].
  Future<void> prepara({
    required String statoPartita,
    required int confermati,
    required bool giocatoreIscritto,
  }) async {
    final String idOrganizzatore = await _creaGiocatore('organizzatore');
    final String idGiocatore = await _creaGiocatore('giocatore');

    final DateTime adesso = DateTime.now().toUtc();
    final DateTime inizioPartita = statoPartita == 'Conclusa'
        ? adesso.subtract(const Duration(days: 2))
        : adesso.add(const Duration(days: 2));
    idPartita =
        (await _client
                .from('partita')
                .insert({
                  'giocatore_id': idOrganizzatore,
                  'data_ora': inizioPartita.toIso8601String(),
                  'tipologia': '5v5',
                  'privacy': 'pubblica',
                  'num_partecipanti_richiesti': _postiTotali,
                  'stato': statoPartita,
                })
                .select('id')
                .single())['id']
            as String;

    // La Prenotazione serve alla generazione delle Quota quando la partita
    // passa a Completa (KCK-368) e al riepilogo del dettaglio.
    final String idGestore = await _creaGestore();
    final String idCampo =
        (await _client
                .from('campo')
                .insert({
                  'gestore_campo_id': idGestore,
                  'nome': 'Campo 2',
                  'ubicazione': 'Centro Sportivo Arechi',
                  'tariffa_oraria': 60,
                  'orari_disponibilita': 'lun-dom 09:00-23:00',
                })
                .select('id')
                .single())['id']
            as String;
    await _client.from('prenotazione').insert({
      'partita_id': idPartita,
      'campo_id': idCampo,
      'intervallo':
          '${_minuto(inizioPartita)}/'
          '${_minuto(inizioPartita.add(const Duration(hours: 1)))}',
      'stato_blocco': 'confermato',
      'costo_concordato': 60,
      'quota_individuale': 6,
      'commissione': 3,
      'netto_gestore': 57,
    });

    // L'organizzatore e' gia' confermato (trigger); si aggiungono il
    // Giocatore del test, se iscritto, e i partecipanti di riempimento.
    final List<String> daIscrivere = [
      if (giocatoreIscritto) idGiocatore,
    ];
    final int riempimento = confermati - 1 - daIscrivere.length;
    for (int indice = 0; indice < riempimento; indice++) {
      daIscrivere.add(await _creaGiocatore('partecipante$indice'));
    }
    if (daIscrivere.isNotEmpty) {
      await _client.from('partecipazione').insert([
        for (final String id in daIscrivere)
          {
            'giocatore_id': id,
            'partita_id': idPartita,
            'risposta_stato': 'confermata',
            'data_risposta': DateTime.now().toUtc().toIso8601String(),
          },
      ]);
    }
  }

  /// Rimuove partita, prenotazione e account creati dallo scenario.
  Future<void> pulisci() async {
    try {
      await _client.from('partita').delete().eq('id', idPartita);
    } catch (_) {
      // La partita puo' non essere stata creata se il setup si e' interrotto.
    }
    try {
      for (final String id in _utentiCreati.reversed) {
        await _client.auth.admin.deleteUser(id);
      }
    } finally {
      await _client.dispose();
    }
  }

  /// Numero di posti di una partita 5v5 (10 partecipanti richiesti).
  static const int _postiTotali = 10;

  /// Crea l'Account Auth fittizio; il trigger del database crea l'Account.
  Future<String> _creaUtente(String alias) async {
    final risposta = await _client.auth.admin.createUser(
      AdminUserAttributes(
        email: _email(alias),
        password: passwordProvaRsvp,
        emailConfirm: true,
        userMetadata: {'nome': 'Prova', 'cognome': alias, 'eta': 30},
      ),
    );
    final String id = risposta.user!.id;
    _utentiCreati.add(id);
    return id;
  }

  /// Crea un Giocatore con Player Card e onboarding completati.
  Future<String> _creaGiocatore(String alias) async {
    final String id = await _creaUtente(alias);
    await _client
        .from('account')
        .update({'ruolo_account': 'Giocatore'})
        .eq('id', id);
    await _client.from('giocatore').insert({
      'account_id': id,
      'ruolo_preferito_in_campo': 'Centrocampista',
      'piede_dominante': 'Destro',
    });
    await _client
        .from('account')
        .update({'stato_onboarding': 'completato'})
        .eq('id', id);
    return id;
  }

  /// Crea il Gestore del campo usato dalla Prenotazione della partita.
  Future<String> _creaGestore() async {
    final String id = await _creaUtente('gestore');
    await _client
        .from('account')
        .update({'ruolo_account': 'GestoreCampo'})
        .eq('id', id);
    await _client.from('gestore_campo').insert({'account_id': id});
    await _client
        .from('account')
        .update({'stato_onboarding': 'completato'})
        .eq('id', id);
    return id;
  }

  /// Crea un'email fittizia univoca per ogni account e per ogni lancio.
  String _email(String alias) => '$alias.$_suffisso@kickly.test';

  /// Formatta una data UTC al minuto, come richiesto da Prenotazione.intervallo.
  static String _minuto(DateTime istante) =>
      istante.toUtc().toIso8601String().substring(0, 16);
}

/// Crea lo scenario del TC e ne garantisce la pulizia a fine test.
Future<ScenarioRsvp> preparaScenarioRsvp({
  required String statoPartita,
  required int confermati,
  required bool giocatoreIscritto,
}) async {
  final ScenarioRsvp scenario = ScenarioRsvp.nuovo();
  addTearDown(scenario.pulisci);
  await scenario.prepara(
    statoPartita: statoPartita,
    confermati: confermati,
    giocatoreIscritto: giocatoreIscritto,
  );
  return scenario;
}

/// Avvia l'app reale e accede con il Giocatore creato dallo scenario.
Future<void> avviaAppEAccedi(
  PatrolIntegrationTester $,
  ScenarioRsvp scenario,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);

  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(const Key('form_login_email')).waitUntilVisible();
  await $(const Key('form_login_email')).enterText(scenario.emailGiocatore);
  await $(const Key('form_login_password')).enterText(passwordProvaRsvp);
  await $(const Key('form_login_accedi')).tap();
  await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
}

/// Apre dalla sezione Partite la card della partita dello scenario; con
/// [disputate] seleziona prima il filtro delle partite concluse.
Future<void> apriPartitaDiProva(
  PatrolIntegrationTester $,
  ScenarioRsvp scenario, {
  bool disputate = false,
}) async {
  await $('Partite').tap();
  if (disputate) {
    await $(const Key('dashboard_filtro_disputate')).tap();
  }

  final Finder partita = find.byKey(
    Key('dashboard_partita_${scenario.idPartita}'),
  );
  await $(partita).scrollTo(
    view: find.byKey(const Key('dashboard_partite')),
    description: 'Partita di prova visibile nella sezione Partite',
  );
  await $(partita).tap();
  await $('Dettaglio partita').waitUntilVisible();
}

/// Legge dalla schermata il contatore dei partecipanti confermati.
Future<String> leggiConteggioPartecipanti(PatrolIntegrationTester $) async {
  final RegExp formatoConteggio = RegExp(r'^\d+ di \d+$');
  final Finder conteggio = find.byWidgetPredicate(
    (Widget widget) =>
        widget is Text && formatoConteggio.hasMatch(widget.data ?? ''),
  );
  final PatrolFinder testo = await $(conteggio)
      .waitUntilVisible(description: 'Contatore dei partecipanti confermati');
  return testo.text!;
}

/// Verifica il conteggio atteso dalla TCS dopo l'azione RSVP.
Future<void> verificaConteggioPartecipanti(
  PatrolIntegrationTester $,
  int attesi,
) async {
  expect(await leggiConteggioPartecipanti($), '$attesi di 10');
}

/// Verifica che il controllo RSVP «Ci sono» sia abilitato nella schermata.
void verificaConfermaAbilitata(PatrolIntegrationTester $) {
  final Finder pulsanteAttivo = find.ancestor(
    of: find.text('Ci sono'),
    matching: find.byWidgetPredicate(
      (Widget widget) => widget is FilledButton && widget.onPressed != null,
    ),
  );
  expect($(pulsanteAttivo), findsOneWidget);
}
