// Dati fittizi e passi comuni dei test di sistema Patrol di RF_PAR_1
// (KCK-333, TC_3.1_1...9, creazione partita).
//
// Non è un test (il nome non finisce in _test.dart). Come per i test RSVP,
// ogni test crea con [ScenarioCreazionePartita] account, campo e (se il TC lo
// richiede) slot occupato e lega, e li elimina a fine test: nessuna
// dipendenza dall'ordine di esecuzione. Le date della TCS (10/11, 15/12 e
// 16/12/2026) sono rese relative all'orologio corrente, come in
// dati_prova_voto_mvp.dart: la TCS le usa come "data passata" e "slot libero
// futuro", e restano tali solo se calcolate rispetto a oggi.
//
// Comando (dalla radice del repo, con Supabase locale, vedi docs/test/patrol.md):
//   patrol test --device emulator-5554 \
//     -t patrol_test/partite/tc_3_1_8_creazione_partita_pubblica_test.dart \
//     --dart-define-from-file=$HOME/kickly-test/config.emulatore.json
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:kickly/features/partite/presentation/form_creazione_partita.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AdminUserAttributes, AuthClientOptions, SupabaseClient;

/// Password non reale usata soltanto dagli account creati nel backend locale.
const String passwordProvaCreazionePartita = 'KicklyProva2026!';

/// Nomi dalla TCS: il campo e la lega delle pre-condizioni.
const String nomeCampoTcs = 'Campo Milone Sarno';
const String nomeLegaTcs = 'Amici del Calcetto';

const String _urlSupabase = String.fromEnvironment('SUPABASE_URL');
const String _chiaveServiceRole = String.fromEnvironment(
  'KICKLY_TEST_SERVICE_ROLE_KEY',
);

/// Rifiuta ogni configurazione non locale prima che la service role possa
/// essere usata: il setup non deve mai scrivere sul progetto condiviso online.
void verificaConfigurazioneLocaleCreazionePartita() {
  if (_urlSupabase.isEmpty || _chiaveServiceRole.isEmpty) {
    throw StateError(
      'Config locale mancante: il config deve fornire SUPABASE_URL e '
      'KICKLY_TEST_SERVICE_ROLE_KEY, da passare con '
      '--dart-define-from-file (vedi docs/test/patrol.md).',
    );
  }

  final Uri? uri = Uri.tryParse(_urlSupabase);
  const Set<String> hostLocali = {'127.0.0.1', 'localhost', '10.0.2.2'};
  if (uri == null || !hostLocali.contains(uri.host) || uri.port != 54321) {
    throw StateError(
      'I test RF_PAR_1 usano la service role: SUPABASE_URL deve puntare '
      'all’istanza Supabase locale sulla porta 54321.',
    );
  }
}

/// Dati fittizi delle pre-condizioni di un solo TC di RF_PAR_1.
///
/// Crea il Giocatore che esegue il test, il Gestore con il campo "Campo Milone
/// Sarno" (tariffa 60,00 €, aperto tutti i giorni dalle 09:00 alle 23:00) e,
/// su richiesta, uno slot già prenotato (TC_3.1_6) o una lega di cui il
/// Giocatore è membro (TC_3.1_9). [pulisci] elimina tutto anche se la
/// preparazione si è interrotta a metà.
class ScenarioCreazionePartita {
  ScenarioCreazionePartita._(this._client, this._suffisso);

  /// Crea un client di setup service role destinato solo al Supabase locale.
  factory ScenarioCreazionePartita.nuovo() {
    verificaConfigurazioneLocaleCreazionePartita();
    final SupabaseClient client = SupabaseClient(
      _urlSupabase,
      _chiaveServiceRole,
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final String suffisso =
        '${DateTime.now().microsecondsSinceEpoch}'
        '${Random().nextInt(1 << 20)}';
    return ScenarioCreazionePartita._(client, suffisso);
  }

  final SupabaseClient _client;
  final String _suffisso;
  final List<String> _utentiCreati = [];
  String? _idLega;

  late final String _idGiocatore;
  late final String _idCampo;

  /// Email fittizia del Giocatore che esegue il test.
  String get emailGiocatore => _email('giocatore');

  /// Identificativo del Giocatore che esegue il test (l'Organizzatore atteso).
  String get idGiocatore => _idGiocatore;

  /// Identificativo del Campo Milone Sarno creato per questo test.
  String get idCampo => _idCampo;

  /// Identificativo della lega "Amici del Calcetto" (solo TC_3.1_9).
  String get idLega => _idLega!;

  /// Nome della lega creata: la TCS usa "Amici del Calcetto", qui con un
  /// suffisso perché il nome di una lega è unico nel database (UC_LEG_1 E1).
  String get nomeLega => '$nomeLegaTcs $_suffisso';

  /// Ubicazione univoca del campo: distingue il campo di questo test da
  /// eventuali altri "Campo Milone Sarno" rimasti sul backend locale.
  String get ubicazioneCampo => 'Sarno $_suffisso';

  /// Equivalente di "15/12/2026 20:00" della TCS: dieci giorni da oggi alle 20.
  DateTime get slotLibero => _giornoAlle(10, 20);

  /// Equivalente di "16/12/2026 20:00" della TCS: undici giorni da oggi alle 20.
  DateTime get slotLega => _giornoAlle(11, 20);

  /// Equivalente di "10/11/2026 19:00" della TCS: una data passata.
  DateTime get dataPassata => _giornoAlle(-25, 19);

  static DateTime _giornoAlle(int giorniDaOggi, int ora) {
    final DateTime adesso = DateTime.now();
    return DateTime(adesso.year, adesso.month, adesso.day + giorniDaOggi, ora);
  }

  /// Crea Giocatore, Gestore e campo; con [slotOccupato] prenota lo slot delle
  /// 20:00 di [slotLibero] con un'altra partita; con [conLega] crea la lega e
  /// iscrive il Giocatore come membro.
  Future<void> prepara({
    bool slotOccupato = false,
    bool conLega = false,
  }) async {
    _idGiocatore = await _creaGiocatore('giocatore');
    final String idGestore = await _creaGestore();
    _idCampo =
        (await _client
                .from('campo')
                .insert({
                  'gestore_campo_id': idGestore,
                  'nome': nomeCampoTcs,
                  'ubicazione': ubicazioneCampo,
                  'tariffa_oraria': 60,
                  'orari_disponibilita': 'lun-dom 09:00-23:00',
                  'tipologia': '5v5',
                })
                .select('id')
                .single())['id']
            as String;

    if (slotOccupato) {
      final String idAltro = await _creaGiocatore('altro');
      final String idPartitaAltro =
          (await _client
                  .from('partita')
                  .insert({
                    'giocatore_id': idAltro,
                    'data_ora': slotLibero.toUtc().toIso8601String(),
                    'tipologia': '5v5',
                    'privacy': 'pubblica',
                    'num_partecipanti_richiesti': 10,
                    'stato': 'Aperta',
                  })
                  .select('id')
                  .single())['id']
              as String;
      await _client.from('prenotazione').insert({
        'partita_id': idPartitaAltro,
        'campo_id': _idCampo,
        'intervallo':
            '${_minuto(slotLibero)}/'
            '${_minuto(slotLibero.add(const Duration(hours: 1)))}',
        'stato_blocco': 'confermato',
        'costo_concordato': 60,
        'quota_individuale': 6,
        'commissione': 3,
        'netto_gestore': 57,
      });
    }

    if (conLega) {
      final dynamic rispostaLega = await _client.rpc(
        'crea_lega',
        params: {
          'p_nome': nomeLega,
          'p_tipologia_match': '5v5',
          'p_privacy': 'privata',
          'p_admin_giocatore_id': _idGiocatore,
        },
      );
      final Map<String, dynamic> lega = rispostaLega is List
          ? rispostaLega.first as Map<String, dynamic>
          : rispostaLega as Map<String, dynamic>;
      _idLega = lega['id'] as String;
    }
  }

  /// Partite organizzate dal Giocatore del test: per i TC di errore devono
  /// restare zero (nessuna partita creata).
  Future<List<Map<String, dynamic>>> partiteDelGiocatore() async =>
      await _client.from('partita').select().eq('giocatore_id', _idGiocatore);

  /// Prenotazioni del Campo Milone Sarno del test: dicono se uno slot è stato
  /// bloccato.
  Future<List<Map<String, dynamic>>> prenotazioniDelCampo() async =>
      await _client.from('prenotazione').select().eq('campo_id', _idCampo);

  /// Partecipazioni di una partita: l'Organizzatore deve risultare tra i
  /// confermati.
  Future<List<Map<String, dynamic>>> partecipazioniDellaPartita(
    String idPartita,
  ) async =>
      await _client.from('partecipazione').select().eq('partita_id', idPartita);

  /// Rimuove lega, campo, partite e account creati dallo scenario.
  ///
  /// Le chiavi esterne sono ON DELETE CASCADE verso account e giocatore:
  /// eliminando gli utenti spariscono partite, prenotazioni e campi; la lega
  /// non dipende dagli utenti e si elimina a parte.
  Future<void> pulisci() async {
    try {
      final String? idLega = _idLega;
      if (idLega != null) {
        await _client.from('lega').delete().eq('id', idLega);
      }
    } catch (_) {
      // La lega può non esistere se il setup si è interrotto.
    }
    try {
      for (final String id in _utentiCreati.reversed) {
        await _client.auth.admin.deleteUser(id);
      }
    } finally {
      await _client.dispose();
    }
  }

  /// Crea l'Account Auth fittizio; il trigger del database crea l'Account.
  Future<String> _creaUtente(String alias) async {
    final risposta = await _client.auth.admin.createUser(
      AdminUserAttributes(
        email: _email(alias),
        password: passwordProvaCreazionePartita,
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

  /// Crea il Gestore proprietario del campo.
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

  /// Email fittizia univoca per ogni account e per ogni lancio.
  String _email(String alias) => '$alias.$_suffisso@kickly.test';

  /// Formatta un istante in UTC al minuto, come Prenotazione.intervallo.
  static String _minuto(DateTime istante) =>
      istante.toUtc().toIso8601String().substring(0, 16);
}

/// Crea lo scenario del TC e ne garantisce la pulizia a fine test.
Future<ScenarioCreazionePartita> preparaScenarioCreazionePartita({
  bool slotOccupato = false,
  bool conLega = false,
}) async {
  final ScenarioCreazionePartita scenario = ScenarioCreazionePartita.nuovo();
  addTearDown(scenario.pulisci);
  await scenario.prepara(slotOccupato: slotOccupato, conLega: conLega);
  return scenario;
}

/// Ripete [operazione] finché riesce: subito dopo aver tolto la modalità aereo
/// la rete dell'emulatore impiega qualche secondo a tornare.
Future<T> conRiprova<T>(Future<T> Function() operazione) async {
  Object? ultimoErrore;
  for (int tentativo = 0; tentativo < 15; tentativo++) {
    try {
      return await operazione();
    } catch (errore) {
      ultimoErrore = errore;
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }
  throw StateError('Rete non tornata disponibile: $ultimoErrore');
}

/// Avvia l'app reale e accede con il Giocatore creato dallo scenario.
Future<void> avviaAppEAccediCreazionePartita(
  PatrolIntegrationTester $,
  ScenarioCreazionePartita scenario,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);

  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(const Key('form_login_email')).waitUntilVisible();
  await $(const Key('form_login_email')).enterText(scenario.emailGiocatore);
  await $(const Key('form_login_password'))
      .enterText(passwordProvaCreazionePartita);
  await $(const Key('form_login_accedi')).tap();
  await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
}

/// Apre FormCreazionePartita dalla sezione Partite (UC_PAR_1 passo 1).
Future<void> apriFormCreazionePartita(PatrolIntegrationTester $) async {
  await $('Partite').tap();
  await $(const Key('dashboard_crea_partita')).waitUntilVisible();
  await $(const Key('dashboard_crea_partita')).tap();
  await $(FormCreazionePartita).waitUntilVisible();
}

/// Apre FormCreazionePartita dalla lega dello scenario (TC_3.1_9), come fa un
/// membro: Leghe, card della lega, «Crea partita di lega».
Future<void> apriFormCreazionePartitaDiLega(
  PatrolIntegrationTester $,
  ScenarioCreazionePartita scenario,
) async {
  await $('Leghe').tap();
  final Key cardLega = Key('vista_leghe_lega_${scenario.idLega}');
  await $(cardLega).waitUntilVisible();
  await $(cardLega).tap();
  await $(DashboardLega).waitUntilVisible();
  await $('Crea partita di lega').scrollTo().tap();
  await $(FormCreazionePartita).waitUntilVisible();
}

/// Seleziona nel menu il Campo Milone Sarno dello scenario.
Future<void> selezionaCampoMilone(
  PatrolIntegrationTester $,
  ScenarioCreazionePartita scenario,
) async {
  await $(const Key('form_creazione_partita_campo')).scrollTo().tap();
  await $(find.textContaining(scenario.ubicazioneCampo)).last.tap();
}

/// Toglie la spunta di «Partita privata»: la TCS usa Privacy "Pubblica", ma il
/// form parte con la partita privata.
Future<void> impostaPartitaPubblica(PatrolIntegrationTester $) async {
  await $(const Key('form_creazione_partita_privata')).scrollTo().tap();
}

/// Sceglie [giorno] nel selettore della data (pulsante GIORNO), partendo dal
/// mese di [partenza] (il giorno già scelto, o oggi).
Future<void> selezionaGiornoDaSelettore(
  PatrolIntegrationTester $,
  DateTime giorno, {
  DateTime? partenza,
}) async {
  final DateTime inizio = partenza ?? DateTime.now();
  await $('Seleziona data').scrollTo().tap();
  final Finder dialogo = find.byType(DatePickerDialog);
  await $(dialogo).waitUntilVisible();

  // Il selettore apre il mese del giorno iniziale: si scorre fino al mese
  // voluto con le frecce, indipendenti dalla lingua del dispositivo.
  final int mesi =
      (giorno.year - inizio.year) * 12 + giorno.month - inizio.month;
  final Finder freccia = find.descendant(
    of: dialogo,
    matching: find.byIcon(mesi > 0 ? Icons.chevron_right : Icons.chevron_left),
  );
  for (int passo = 0; passo < mesi.abs(); passo++) {
    await $(freccia).tap();
  }

  await $(find.descendant(of: dialogo, matching: find.text('${giorno.day}')))
      .tap();
  // L'ultimo pulsante di testo del dialogo è la conferma (OK).
  await $(find.descendant(of: dialogo, matching: find.byType(TextButton)).last)
      .tap();
}

/// Sceglie [ora]:[minuto] nel selettore dell'orario (pulsante INIZIO) usando
/// l'inserimento da tastiera, che funziona sia con l'orologio a 24 ore sia con
/// quello a 12 ore (AM/PM) dell'emulatore.
Future<void> selezionaOraDaSelettore(
  PatrolIntegrationTester $,
  int ora,
  int minuto,
) async {
  await $('Seleziona ora').scrollTo().tap();
  final Finder dialogo = find.byType(TimePickerDialog);
  await $(dialogo).waitUntilVisible();

  // Passa dal quadrante all'inserimento numerico.
  await $(
    find.descendant(
      of: dialogo,
      matching: find.byWidgetPredicate(
        (Widget widget) =>
            widget is Icon &&
            (widget.icon == Icons.keyboard_outlined ||
                widget.icon == Icons.keyboard),
      ),
    ),
  ).tap();

  final bool formato12Ore = find
      .descendant(of: dialogo, matching: find.text('PM'))
      .evaluate()
      .isNotEmpty;
  final int oraMostrata = formato12Ore ? (ora % 12 == 0 ? 12 : ora % 12) : ora;
  final Finder campi = find.descendant(
    of: dialogo,
    matching: find.byType(TextField),
  );
  await $(campi.at(0)).enterText('$oraMostrata');
  await $(campi.at(1)).enterText(minuto.toString().padLeft(2, '0'));
  if (formato12Ore) {
    await $(
      find.descendant(
        of: dialogo,
        matching: find.text(ora >= 12 ? 'PM' : 'AM'),
      ),
    ).tap();
  }
  await $(find.descendant(of: dialogo, matching: find.byType(TextButton)).last)
      .tap();
}

/// Tocca un orario libero della disponibilità del campo (es. "20:00"), che
/// imposta anche il giorno mostrato: va usato dopo aver scelto campo e giorno.
Future<void> selezionaOrarioLibero(
  PatrolIntegrationTester $,
  String orario,
) async {
  await $(orario).scrollTo().tap();
}

/// Preme «Crea partita» (il pulsante in basso, non il titolo della schermata).
Future<void> premiCreaPartita(PatrolIntegrationTester $) async {
  await $(find.widgetWithText(FilledButton, 'Crea partita')).tap();
  await $.pumpAndSettle();
}

/// Verifica che il form non abbia aperto il riepilogo, che non esista alcuna
/// partita dell'utente e che nessuno slot del campo sia stato bloccato:
/// oracolo comune dei TC di errore (la TCS: "non crea la partita, non prenota
/// alcuno slot"). Con [prenotazioniPreesistenti] si ammettono quelle
/// create dallo scenario (TC_3.1_6).
Future<void> verificaCreazioneBloccata(
  PatrolIntegrationTester $,
  ScenarioCreazionePartita scenario, {
  int prenotazioniPreesistenti = 0,
}) async {
  expect($('Riepilogo partita'), findsNothing);
  expect(await scenario.partiteDelGiocatore(), isEmpty);
  expect(
    await scenario.prenotazioniDelCampo(),
    hasLength(prenotazioniPreesistenti),
  );
}
