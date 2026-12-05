// Dati fittizi e preparazione/pulizia degli scenari Patrol per RF_POS_1
// (TC_4.1_1...10). Le date concrete della TCS sono rese relative all'orologio
// corrente per mantenere aperte/chiuse le finestre richieste dal singolo TC.
import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart'
    show AdminUserAttributes, AuthClientOptions, SupabaseClient;

/// Password non reale usata soltanto dagli account creati nel backend locale.
const String passwordProvaVotoMvp = 'KicklyProva2026!';

/// Nomi fittizi della partita e del campo indicati nella TCS.
const String nomePartitaProva = 'Calcetto 5 vs 5';
const String nomeCampoProva = 'Campo 2';
const String ubicazioneCampoProva = 'Centro Sportivo Arechi';

const String _urlSupabase = String.fromEnvironment('SUPABASE_URL');
const String _chiaveServiceRole = String.fromEnvironment(
  'KICKLY_TEST_SERVICE_ROLE_KEY',
);

const List<String> _aliasPartecipanti = [
  'davide',
  'luca',
  'marco',
  'giocatore4',
  'giocatore5',
  'giocatore6',
  'giocatore7',
  'giocatore8',
  'giocatore9',
  'giocatore10',
];

const List<(String, String)> _nomiPartecipanti = [
  ('Davide', 'Parisi'),
  ('Luca', 'Bianchi'),
  ('Marco', 'Rossi'),
  ('Giocatore', 'Prova 4'),
  ('Giocatore', 'Prova 5'),
  ('Giocatore', 'Prova 6'),
  ('Giocatore', 'Prova 7'),
  ('Giocatore', 'Prova 8'),
  ('Giocatore', 'Prova 9'),
  ('Giocatore', 'Prova 10'),
];

/// Rifiuta ogni configurazione non locale prima che la service role possa
/// essere usata: il setup non deve mai scrivere sul progetto condiviso online.
void verificaConfigurazioneLocaleVotoMvp() {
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
      'I test RF_POS_1 usano la service role: SUPABASE_URL deve puntare '
      'all’istanza Supabase locale sulla porta 54321.',
    );
  }
}

/// Rappresenta una partita fittizia e i dati collegati per un solo test.
///
/// Ogni esecuzione crea account e identificativi nuovi; [pulisci] elimina la
/// partita, l'eventuale lega e gli account anche se la preparazione si arresta.
class ScenarioVotoMVP {
  /// Inizializza lo scenario con client e suffisso univoco per isolare i dati
  /// di ogni test e usare solo il backend locale verificato da [nuovo].
  ScenarioVotoMVP._(this._client, this._suffisso);

  /// Crea un client di setup service role destinato solo al Supabase locale.
  factory ScenarioVotoMVP.nuovo() {
    verificaConfigurazioneLocaleVotoMvp();
    final SupabaseClient client = SupabaseClient(
      _urlSupabase,
      _chiaveServiceRole,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final String suffisso =
        '${DateTime.now().microsecondsSinceEpoch}'
        '${Random().nextInt(1 << 20)}';
    return ScenarioVotoMVP._(client, suffisso);
  }

  final SupabaseClient _client;
  final String _suffisso;
  final List<String> _utentiCreati = [];
  final Map<String, String> _giocatoriId = {};
  final Map<String, String> _partecipazioniId = {};

  late final String idGestore;
  late final String idCampo;
  late final String idPartita;
  String? idLega;
  late final String statoPartita;
  late final String emailVotante;

  /// Restituisce l'identificativo tecnico del Votante Davide.
  String get idDavide => _giocatoriId['davide']!;

  /// Restituisce l'identificativo tecnico del candidato Luca.
  String get idLuca => _giocatoriId['luca']!;

  /// Restituisce l'identificativo tecnico del candidato Marco.
  String get idMarco => _giocatoriId['marco']!;

  /// Restituisce l'identificativo della Giocatrice non partecipante Giulia.
  String get idGiulia => _giocatoriId['giulia']!;

  /// Restituisce l'identificativo del Giocatore non partecipante Paolo.
  String get idPaolo => _giocatoriId['paolo']!;

  /// Chiave fittizia della card di partecipazione del Votante.
  String get idPartecipazioneDavide => _partecipazioniId[idDavide]!;

  /// Chiave fittizia della card di partecipazione di Luca.
  String get idPartecipazioneLuca => _partecipazioniId[idLuca]!;

  /// Chiave fittizia della card di partecipazione di Marco.
  String get idPartecipazioneMarco => _partecipazioniId[idMarco]!;

  /// Chiave fittizia di una partecipazione in fondo all'elenco votabile.
  String get idUltimaPartecipazione =>
      _partecipazioniId[_giocatoriId[_aliasPartecipanti.last]!]!;

  /// Restituisce gli ID attesi delle partecipazioni votabili, escluso Davide.
  List<String> get idPartecipazioniVotabiliAttese => [
    for (final String alias in _aliasPartecipanti.skip(1))
      _partecipazioniId[_giocatoriId[alias]!]!,
  ];

  /// Nome della lega di prova visualizzata nella tab Leghe per TC_4.1_3.
  String get nomeLega => 'Lega prova MVP $_suffisso';

  /// Crea account, partita, campo, votazione e condizioni specifiche del TC.
  Future<void> prepara({
    required String statoPartita,
    required bool votazioneAperta,
    bool votoPrecedente = false,
    bool legaPerAccessoNonPartecipante = false,
  }) async {
    this.statoPartita = statoPartita;

    idGestore = await _creaUtente('gestore', 'Gestore', 'Prova');
    await _completaOnboardingGestore(idGestore);

    for (int indice = 0; indice < _aliasPartecipanti.length; indice++) {
      final String alias = _aliasPartecipanti[indice];
      final (String nome, String cognome) = _nomiPartecipanti[indice];
      _giocatoriId[alias] = await _creaGiocatore(alias, nome, cognome);
    }
    _giocatoriId['giulia'] = await _creaGiocatore('giulia', 'Giulia', 'Neri');
    _giocatoriId['paolo'] = await _creaGiocatore('paolo', 'Paolo', 'Verdi');
    emailVotante = legaPerAccessoNonPartecipante
        ? _email('giulia')
        : _email('davide');

    if (legaPerAccessoNonPartecipante) {
      idLega = await _creaLegaFittizia();
    } else {
      idLega = null;
    }

    idCampo =
        (await _client
                .from('campo')
                .insert({
                  'gestore_campo_id': idGestore,
                  'nome': nomeCampoProva,
                  'ubicazione': ubicazioneCampoProva,
                  'tariffa_oraria': 60,
                  'orari_disponibilita': 'lun-dom 09:00-23:00',
                })
                .select('id')
                .single())['id']
            as String;

    final DateTime adesso = DateTime.now().toUtc();
    final bool conclusa = statoPartita == 'Conclusa';
    final DateTime inizioPartita = conclusa
        ? adesso.subtract(const Duration(days: 2))
        : adesso.add(const Duration(days: 2));
    idPartita =
        (await _client
                .from('partita')
                .insert({
                  'giocatore_id': idDavide,
                  'lega_id': idLega,
                  'data_ora': inizioPartita.toIso8601String(),
                  'tipologia': '5v5',
                  'privacy': idLega == null ? 'pubblica' : 'privata',
                  'num_partecipanti_richiesti': 10,
                  'stato': statoPartita,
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

    await _creaPartecipazioni(legaPerAccessoNonPartecipante);

    if (conclusa) {
      final DateTime scadenza = votazioneAperta
          ? adesso.add(const Duration(hours: 2))
          : adesso.subtract(const Duration(hours: 2));
      final String idVotazione =
          (await _client
                  .from('votazione_mvp')
                  .insert({
                    'partita_id': idPartita,
                    'stato_votazione': votazioneAperta ? 'aperta' : 'chiusa',
                    'scadenza': scadenza.toIso8601String(),
                  })
                  .select('id')
                  .single())['id']
              as String;
      if (votoPrecedente) {
        await _client.from('preferenza_voto_mvp').insert({
          'votazione_id': idVotazione,
          'votante_id': idDavide,
          'votato_id': idLuca,
        });
      }
    }
  }

  /// Restituisce il voto salvato per l'utente di prova, se presente.
  Future<String?> votoDiDavide() async {
    final Map<String, dynamic>? riga = await _client
        .from('preferenza_voto_mvp')
        .select('votato_id')
        .eq('votante_id', idDavide)
        .maybeSingle();
    return riga?['votato_id'] as String?;
  }

  /// Conta le preferenze che hanno scelto Luca nella votazione della partita.
  Future<int> votiPerLuca() async {
    final List<Map<String, dynamic>> righe = await _client
        .from('preferenza_voto_mvp')
        .select('votante_id')
        .eq('votato_id', idLuca);
    return righe.length;
  }

  /// Restituisce l'id della partecipazione solo se il giocatore è convocato.
  String? idPartecipazionePerGiocatore(String idGiocatore) =>
      _partecipazioniId[idGiocatore];

  /// Rimuove i dati dipendenti e gli account creati per lo scenario.
  Future<void> pulisci() async {
    try {
      final String? lega = idLega;
      if (lega != null) {
        await _client.from('lega').delete().eq('id', lega);
      }
      if (_utentiCreati.isNotEmpty) {
        for (final String id in _utentiCreati.reversed) {
          await _client.auth.admin.deleteUser(id);
        }
      }
    } finally {
      await _client.dispose();
    }
  }

  /// Crea una lega privata fittizia con Giulia membro ma non partecipante.
  Future<String> _creaLegaFittizia() async {
    final String id =
        (await _client
                .from('lega')
                .insert({
                  'nome': nomeLega,
                  'tipologia_match': '5v5',
                  'privacy': 'privata',
                })
                .select('id')
                .single())['id']
            as String;
    await _client.from('membro_lega').insert([
      {'lega_id': id, 'giocatore_id': idDavide},
      {'lega_id': id, 'giocatore_id': idGiulia},
    ]);
    await _client.from('amministratore_lega').insert({
      'lega_id': id,
      'giocatore_id': idDavide,
    });
    return id;
  }

  /// Crea i dieci partecipanti confermati, mantenendo Giulia e Paolo fuori.
  Future<void> _creaPartecipazioni(bool legaPerAccessoNonPartecipante) async {
    await _client.from('partecipazione').insert([
      for (final String alias in _aliasPartecipanti.skip(1))
        {
          'giocatore_id': _giocatoriId[alias],
          'partita_id': idPartita,
          'risposta_stato': 'confermata',
          'data_risposta': DateTime.now().toUtc().toIso8601String(),
        },
    ]);
    final List<Map<String, dynamic>> righe = await _client
        .from('partecipazione')
        .select('id, giocatore_id')
        .eq('partita_id', idPartita);
    for (final Map<String, dynamic> riga in righe) {
      _partecipazioniId[riga['giocatore_id'] as String] = riga['id'] as String;
    }

    if (legaPerAccessoNonPartecipante) {
      // La sola appartenenza di Giulia alla lega non crea una partecipazione.
      if (_partecipazioniId.containsKey(idGiulia)) {
        throw StateError('Giulia non deve partecipare alla partita del TC.');
      }
    }
  }

  /// Crea l'Account Auth fittizio; il trigger del database crea l'Account.
  Future<String> _creaUtente(String alias, String nome, String cognome) async {
    final risposta = await _client.auth.admin.createUser(
      AdminUserAttributes(
        email: _email(alias),
        password: passwordProvaVotoMvp,
        emailConfirm: true,
        userMetadata: {'nome': nome, 'cognome': cognome, 'eta': 30},
      ),
    );
    final String id = risposta.user!.id;
    _utentiCreati.add(id);
    return id;
  }

  /// Completa il ruolo e la Player Card rispettando i trigger di onboarding.
  Future<String> _creaGiocatore(
    String alias,
    String nome,
    String cognome,
  ) async {
    final String id = await _creaUtente(alias, nome, cognome);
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

  /// Completa il profilo del Gestore e rende possibile la creazione del campo.
  Future<void> _completaOnboardingGestore(String id) async {
    await _client
        .from('account')
        .update({'ruolo_account': 'GestoreCampo'})
        .eq('id', id);
    await _client.from('gestore_campo').insert({'account_id': id});
    await _client
        .from('account')
        .update({'stato_onboarding': 'completato'})
        .eq('id', id);
  }

  /// Crea un'email fittizia univoca per ogni account e run del test.
  String _email(String alias) => '$alias.$_suffisso@kickly.test';

  /// Formatta una data UTC al minuto, come richiesto da Prenotazione.intervallo.
  static String _minuto(DateTime istante) =>
      istante.toUtc().toIso8601String().substring(0, 16);
}
