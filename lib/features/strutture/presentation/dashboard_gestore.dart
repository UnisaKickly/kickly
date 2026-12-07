// Boundary DashboardGestore della tabella degli oggetti del RAD (§3.4.4.1.1,
// sezione Pagamenti): "permette di configurare campi, tariffe e disponibilita'
// e consultare prenotazione e accrediti" (RF_ACC_1, RF_PAG_2).
//
// Una sola classe per le quattro schermate del percorso NP_GES, come
// Dashboard per le sezioni del Giocatore: Home (UI_GES_2), elenco dei campi
// (UI_GES_1), modulo del campo (UI_GES_3), Prenotazioni e accrediti
// (UI_GES_4). La barra di navigazione la fornisce ShellNavigazioneGestore.
//
// Ordine delle chiamate (non c'e' un sequence diagram per il Gestore):
// - Home: DashboardGestore -> RegistrazioneControl.accountAutenticato (nome e
//   account di pagamento), GestioneCampiControl.visualizzaCampiGestore,
//   GestioneTransazioniControl.riepilogoAccrediti e
//   GestionePartitaControl.visualizzaPrenotazioniGestore (prossime
//   prenotazioni);
// - Prenotazioni e accrediti: DashboardGestore ->
//   GestionePartitaControl.visualizzaPrenotazioniGestore e
//   GestioneTransazioniControl.riepilogoAccrediti (ogni prenotazione e'
//   abbinata al proprio accredito tramite `Transazione.prenotazioneId`; la
//   Boundary raggruppa per giorno le prossime nell'agenda, KCK-396);
// - "Collega account": DashboardGestore ->
//   GestioneTransazioniControl.avviaCollegamentoAccount -> GatewayPagamenti
//   (Edge Function `pagamenti`, azione onboarding_gestore) -> URL aperto in
//   un browser;
// - modulo del campo: DashboardGestore -> GestioneCampiControl.salvaCampo ->
//   CampoRepository.createCampo / updateCampo.
// La GUI chiama solo i Control tramite i provider di lib/core/provider (DG9) e
// non vede mai chiavi, IBAN o dati di carta (RNF_IN_1).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/autenticazione_provider.dart';
import '../../../core/provider/gestione_partita_provider.dart';
import '../../../core/provider/gestione_transazioni_provider.dart';
import '../../../core/provider/registrazione_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../../core/widget/segnaposto_caricamento.dart';
import '../../pagamenti/domain/transazione.dart';
import '../../partite/domain/prenotazione.dart';
import '../../utenza/domain/account.dart';
import '../../utenza/domain/gestore_campo.dart';
import '../domain/campo.dart';
import '../domain/gestione_campi_control.dart';

/// Sezione della DashboardGestore mostrata dalla shell del Gestore.
enum _Sezione { home, campi, accrediti, campo }

/// Schermate del Gestore del Campo: Home, campi, accrediti e modulo campo.
class DashboardGestore extends StatelessWidget {
  /// Home del Gestore (UI_GES_2): campi attivi, accrediti, ultimi movimenti e
  /// collegamento dell'account di pagamento.
  const DashboardGestore.home({super.key})
    : _sezione = _Sezione.home,
      campo = null;

  /// Elenco dei campi della struttura (UI_GES_1) con "Aggiungi un campo".
  const DashboardGestore.campi({super.key})
    : _sezione = _Sezione.campi,
      campo = null;

  /// Prenotazioni e accrediti (UI_GES_4): totali, agenda delle prossime
  /// prenotazioni per giorno e movimenti.
  const DashboardGestore.accrediti({super.key})
    : _sezione = _Sezione.accrediti,
      campo = null;

  /// Modulo di un campo (UI_GES_3): nuovo se [campo] e' null, altrimenti
  /// modifica di quello indicato.
  const DashboardGestore.campo({this.campo, super.key})
    : _sezione = _Sezione.campo;

  final _Sezione _sezione;

  /// Campo da modificare nel modulo; null per un campo nuovo o per le altre
  /// sezioni.
  final Campo? campo;

  @override
  /// Sceglie la schermata in base alla sezione.
  Widget build(BuildContext context) {
    return switch (_sezione) {
      _Sezione.home => const _Home(),
      _Sezione.campi => const _ElencoCampi(),
      _Sezione.accrediti => const _Accrediti(),
      _Sezione.campo => _ModuloCampo(campo: campo),
    };
  }
}

/// Ricarica i dati quando la scheda torna visibile.
///
/// La shell del Gestore mantiene in vita le schede gia' aperte (come quella
/// del Giocatore): senza questo, dopo aver modificato un campo la Home e
/// "Prenotazioni" continuerebbero a mostrare i valori vecchi. Una scheda non
/// selezionata e' sotto un `TickerMode` disattivato: quando torna attivo si
/// rileggono i dati senza mostrare di nuovo il caricamento.
mixin _RicaricaQuandoVisibile<T extends StatefulWidget> on State<T> {
  bool _eraVisibile = true;

  /// Rilegge i dati senza sostituire la schermata con il caricamento.
  Future<void> ricaricaInSilenzio();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool visibile = TickerMode.valuesOf(context).enabled;
    if (visibile && !_eraVisibile) {
      ricaricaInSilenzio();
    }
    _eraVisibile = visibile;
  }
}

/// Importo in euro con notazione italiana.
String _euro(double importo) =>
    '€ ${importo.toStringAsFixed(2).replaceAll('.', ',')}';

/// Nomi dei giorni, nell'ordine di `DateTime.weekday` (lun = 1 ... dom = 7).
const List<String> _nomiGiorni = [
  'Lunedì',
  'Martedì',
  'Mercoledì',
  'Giovedì',
  'Venerdì',
  'Sabato',
  'Domenica',
];

/// Nomi dei mesi, nell'ordine di `DateTime.month` (gennaio = 1). Servono
/// all'agenda: l'app non ha la localizzazione italiana (niente `intl`).
const List<String> _nomiMesi = [
  'gennaio',
  'febbraio',
  'marzo',
  'aprile',
  'maggio',
  'giugno',
  'luglio',
  'agosto',
  'settembre',
  'ottobre',
  'novembre',
  'dicembre',
];

/// Prenotazione di un campo del Gestore con inizio e fine dello slot, come la
/// restituisce GestionePartitaControl.visualizzaPrenotazioniGestore.
typedef _VocePrenotazione = ({
  Campo campo,
  Prenotazione prenotazione,
  DateTime inizio,
  DateTime fine,
});

/// Giorno e ora di inizio dello slot, es. "Giovedì 29 · 21:00" (o con il
/// giorno abbreviato, "Gio 29 · 21:00").
String _quando(DateTime inizio, {bool breve = false}) {
  final DateTime locale = inizio.toLocal();
  final String giorno = _nomiGiorni[locale.weekday - 1];
  return '${breve ? giorno.substring(0, 3) : giorno} ${locale.day} · '
      '${_hhmm(locale.hour * 60 + locale.minute)}';
}

/// Ora locale di un istante come "HH:MM".
String _orario(DateTime istante) {
  final DateTime locale = istante.toLocal();
  return _hhmm(locale.hour * 60 + locale.minute);
}

/// Durata dello slot in minuti.
int _minuti(_VocePrenotazione voce) =>
    voce.fine.difference(voce.inizio).inMinutes;

/// Giorno locale (a mezzanotte) di un istante, per raggruppare l'agenda.
DateTime _giorno(DateTime istante) {
  final DateTime locale = istante.toLocal();
  return DateTime(locale.year, locale.month, locale.day);
}

/// Intestazione di un giorno dell'agenda: "Oggi", "Domani" oppure, per gli
/// altri giorni, "Sabato 12 dicembre". [giorno] e [oggi] sono giorni locali
/// a mezzanotte (vedi [_giorno]).
String _etichettaGiorno(DateTime giorno, DateTime oggi) {
  if (giorno == oggi) return 'Oggi';
  if (giorno == DateTime(oggi.year, oggi.month, oggi.day + 1)) return 'Domani';
  return '${_nomiGiorni[giorno.weekday - 1]} ${giorno.day} '
      '${_nomiMesi[giorno.month - 1]}';
}

/// Raggruppa per giorno locale di inizio le prenotazioni dell'agenda,
/// mantenendo l'ordine ricevuto (per inizio, da visualizzaPrenotazioniGestore).
/// Uno slot iniziato prima di [oggi] e non ancora finito (a cavallo della
/// mezzanotte) va sotto "Oggi", cosi' l'agenda non parte da un giorno passato.
Map<DateTime, List<_VocePrenotazione>> _raggruppaPerGiorno(
  List<_VocePrenotazione> voci,
  DateTime oggi,
) {
  final Map<DateTime, List<_VocePrenotazione>> gruppi = {};
  for (final _VocePrenotazione v in voci) {
    final DateTime giorno = _giorno(v.inizio);
    gruppi.putIfAbsent(giorno.isBefore(oggi) ? oggi : giorno, () => []).add(v);
  }
  return gruppi;
}

/// Etichetta dello stato del blocco della prenotazione (UI_GES_2).
String _etichettaStato(String statoBlocco) => switch (statoBlocco) {
  StatoBlocco.confermato => 'CONFERMATA',
  StatoBlocco.bloccato => 'QUOTE IN CORSO',
  _ => 'ANNULLATA',
};

/// Colore dello stato del blocco: accento se confermata, errore se annullata.
Color _coloreStato(String statoBlocco) => switch (statoBlocco) {
  StatoBlocco.confermato => ColoriKickly.accento,
  StatoBlocco.bloccato => ColoriKickly.testoSecondario,
  _ => ColoriKickly.errore,
};

/// Minuti dalla mezzanotte come "HH:MM".
String _hhmm(int minuti) =>
    '${(minuti ~/ 60).toString().padLeft(2, '0')}:'
    '${(minuti % 60).toString().padLeft(2, '0')}';

/// Descrizione leggibile degli orari di un campo, es. "Lunedì – Domenica,
/// 09:00 – 23:00"; il testo grezzo se non e' interpretabile.
String _descriviOrari(GestioneCampiControl control, Campo campo) {
  final orari = control.interpretaOrariDisponibilita(campo.orariDisponibilita);
  if (orari == null) return campo.orariDisponibilita;
  final giorni = orari.giornoInizio == orari.giornoFine
      ? _nomiGiorni[orari.giornoInizio - 1]
      : '${_nomiGiorni[orari.giornoInizio - 1]} – '
            '${_nomiGiorni[orari.giornoFine - 1]}';
  return '$giorni, ${_hhmm(orari.aperturaMinuti)} – '
      '${_hhmm(orari.chiusuraMinuti)}';
}

/// Etichetta della tipologia di un campo, es. "5vs5" da `5v5`, come nel
/// mock-up UI_GES_3 (stessa conversione del valore di FormCreazionePartita,
/// che pero' mostra "5 vs 5"); "Tipo da definire" per i campi creati prima
/// di KCK-395 (D33).
String _descriviTipologia(String? tipologia) =>
    tipologia == null ? 'Tipo da definire' : tipologia.replaceFirst('v', 'vs');

/// Messaggio dell'errore da mostrare all'utente.
String _messaggio(Object errore) =>
    errore is AppException ? errore.message : AppException.unexpected().message;

/// Riquadro con messaggio d'errore e "Riprova".
Widget _erroreConRiprova(String messaggio, VoidCallback onRiprova) {
  return Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            messaggio,
            textAlign: TextAlign.center,
            style: const TextStyle(color: ColoriKickly.errore),
          ),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRiprova, child: const Text('Riprova')),
        ],
      ),
    ),
  );
}

/// Etichetta maiuscola di sezione, come negli altri mock-up.
Widget _titoloSezione(BuildContext context, String testo) {
  return Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(testo, style: Theme.of(context).textTheme.labelMedium),
  );
}

// ---------------------------------------------------------------------------
// Home (UI_GES_2)
// ---------------------------------------------------------------------------

/// Home del Gestore: saluto, indicatori, ultimi accrediti e account.
class _Home extends ConsumerStatefulWidget {
  const _Home();

  @override
  ConsumerState<_Home> createState() => _HomeState();
}

class _HomeState extends ConsumerState<_Home>
    with _RicaricaQuandoVisibile<_Home> {
  GestoreCampo? _gestore;
  List<Campo> _campi = const [];
  List<Transazione> _movimenti = const [];
  List<_VocePrenotazione> _prenotazioni = const [];
  double _accreditato = 0;
  double _inAttesa = 0;
  bool _caricamento = true;
  String? _errore;
  bool _collegamentoInCorso = false;
  String? _erroreCollegamento;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  @override
  Future<void> ricaricaInSilenzio() => _carica(silenzioso: true);

  /// Legge account, campi e accrediti del Gestore e aggiorna la schermata.
  /// Con [silenzioso] i dati gia' mostrati restano visibili durante la lettura.
  Future<void> _carica({bool silenzioso = false}) async {
    setState(() {
      _caricamento = !silenzioso;
      _errore = null;
    });
    try {
      final String? id = ref
          .read(autenticazioneControlProvider)
          .idAccountAutenticato;
      if (id == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final Account? account = await ref
          .read(registrazioneControlProvider)
          .accountAutenticato();
      final campi = await ref
          .read(gestioneCampiControlProvider)
          .visualizzaCampiGestore(id);
      final riepilogo = await ref
          .read(gestioneTransazioniControlProvider)
          .riepilogoAccrediti(id);
      final prenotazioni = await ref
          .read(gestionePartitaControlProvider)
          .visualizzaPrenotazioniGestore(id);
      if (!mounted) return;
      setState(() {
        _gestore = account is GestoreCampo ? account : null;
        _campi = campi;
        _prenotazioni = prenotazioni;
        _movimenti = riepilogo.movimenti;
        _accreditato = riepilogo.totaleAccreditato;
        _inAttesa = prenotazioni
            .where(
              (_VocePrenotazione voce) =>
                  voce.prenotazione.statoBlocco != StatoBlocco.liberato &&
                  !riepilogo.movimenti.any(
                    (Transazione movimento) =>
                        movimento.prenotazioneId == voce.prenotazione.id &&
                        movimento.stato == StatoTransazione.completata,
                  ),
            )
            .fold<double>(
              0,
              (double totale, _VocePrenotazione voce) =>
                  totale + voce.prenotazione.nettoGestore,
            );
        _caricamento = false;
      });
    } on Object catch (errore) {
      if (!mounted) return;
      setState(() {
        _caricamento = false;
        _errore = _messaggio(errore);
      });
    }
  }

  /// Chiede l'URL della procedura guidata del fornitore e lo apre in un
  /// browser (UI_GES_1 "Collega account").
  Future<void> _collegaAccount() async {
    setState(() {
      _collegamentoInCorso = true;
      _erroreCollegamento = null;
    });
    try {
      final String url = await ref
          .read(gestioneTransazioniControlProvider)
          .avviaCollegamentoAccount();
      final Uri? uri = Uri.tryParse(url);
      if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
        throw AppException.unexpected(originalError: url);
      }
      final bool aperto = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!aperto) {
        throw AppException.unexpected(originalError: 'launchUrl false');
      }
    } on Object catch (errore) {
      if (!mounted) return;
      setState(() => _erroreCollegamento = _messaggio(errore));
    } finally {
      if (mounted) setState(() => _collegamentoInCorso = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_caricamento) {
      return const SegnapostoCaricamento();
    }
    if (_errore != null) return _erroreConRiprova(_errore!, _carica);

    final GestioneCampiControl campiControl = ref.read(
      gestioneCampiControlProvider,
    );
    final bool collegato = _gestore?.idAccountPagamenti != null;
    final String nome = _gestore == null
        ? 'Gestore'
        : '${_gestore!.nome} ${_gestore!.cognome}';

    return RefreshIndicator(
      onRefresh: _carica,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          Text(nome, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            _campi.length == 1
                ? '1 campo nella tua struttura'
                : '${_campi.length} campi nella tua struttura',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _indicatore(
                  'ACCREDITATO',
                  _euro(_accreditato),
                  'già disposto dal fornitore',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _indicatore(
                  'IN ATTESA',
                  _euro(_inAttesa),
                  'da accreditare',
                  evidenza: true,
                ),
              ),
            ],
          ),
          _titoloSezione(context, 'PROSSIME PRENOTAZIONI'),
          ..._prossimePrenotazioni(context),
          _titoloSezione(context, 'ULTIMI ACCREDITI'),
          if (_movimenti.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Nessun accredito per ora. Compariranno quando una partita '
                  'prenotata sui tuoi campi sarà confermata.',
                  key: const Key('dashboard_gestore_nessun_accredito'),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            )
          else
            for (final Transazione t in _movimenti.take(3)) _movimento(t),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('dashboard_gestore_gestisci_campi'),
              onPressed: () => context.go('/gestore/campi'),
              child: const Text('Gestisci campi, tariffe e disponibilità'),
            ),
          ),
          _titoloSezione(context, 'ACCREDITI'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    collegato
                        ? 'Account di pagamento collegato: riceverai le quote '
                              'al netto della commissione di Kickly.'
                        : 'Per ricevere le quote collega un account presso il '
                              'fornitore di pagamento. I dati bancari restano '
                              'presso di lui.',
                    key: const Key('dashboard_gestore_stato_account'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    key: const Key('dashboard_gestore_collega_account'),
                    onPressed: _collegamentoInCorso ? null : _collegaAccount,
                    child: _collegamentoInCorso
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            collegato ? 'Aggiorna account' : 'Collega account',
                          ),
                  ),
                  if (_erroreCollegamento != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        _erroreCollegamento!,
                        key: const Key('dashboard_gestore_errore_collegamento'),
                        style: const TextStyle(color: ColoriKickly.errore),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _titoloSezione(context, 'I TUOI CAMPI'),
          if (_campi.isEmpty)
            Text(
              'Non hai ancora campi: aggiungine uno per essere prenotabile.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            for (final Campo c in _campi)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${c.nome} · ${_descriviTipologia(c.tipologia)} · '
                  '${_euro(c.tariffaOraria)}/ora · '
                  '${_descriviOrari(campiControl, c)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
        ],
      ),
    );
  }

  /// Prenotazioni confermate di oggi (riga di riepilogo) e le prossime tre
  /// non ancora finite e non annullate, in ordine di inizio (UI_GES_2).
  List<Widget> _prossimePrenotazioni(BuildContext context) {
    final DateTime adesso = DateTime.now();
    final int oggi = _prenotazioni.where((_VocePrenotazione v) {
      final DateTime inizio = v.inizio.toLocal();
      return v.prenotazione.statoBlocco == StatoBlocco.confermato &&
          inizio.year == adesso.year &&
          inizio.month == adesso.month &&
          inizio.day == adesso.day;
    }).length;
    final List<_VocePrenotazione> prossime = _prenotazioni
        .where(
          (_VocePrenotazione v) =>
              v.prenotazione.statoBlocco != StatoBlocco.liberato &&
              v.fine.isAfter(adesso),
        )
        .take(3)
        .toList();
    return [
      Text(
        oggi == 1
            ? 'Oggi: 1 prenotazione confermata'
            : 'Oggi: $oggi prenotazioni confermate',
        key: const Key('dashboard_gestore_prenotazioni_oggi'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      if (prossime.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Nessuna prenotazione in arrivo. Compariranno quando un '
              'giocatore prenoterà uno dei tuoi campi.',
              key: const Key('dashboard_gestore_nessuna_prenotazione'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        )
      else
        for (final _VocePrenotazione v in prossime) _CartaPrenotazione(voce: v),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const Key('dashboard_gestore_tutte_prenotazioni'),
          onPressed: () => context.go('/gestore/accrediti'),
          child: const Text('Tutte le prenotazioni e gli accrediti'),
        ),
      ),
    ];
  }

  /// Riquadro con un indicatore numerico.
  Widget _indicatore(
    String etichetta,
    String valore,
    String nota, {
    bool evidenza = false,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(etichetta, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 6),
            Text(
              valore,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: evidenza ? ColoriKickly.accento : ColoriKickly.testo,
              ),
            ),
            const SizedBox(height: 4),
            Text(nota, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  /// Riga di un accredito con importo e stato.
  Widget _movimento(Transazione t) => _RigaAccredito(transazione: t);
}

// ---------------------------------------------------------------------------
// Elenco dei campi (UI_GES_1)
// ---------------------------------------------------------------------------

/// Elenco dei campi del Gestore con "Aggiungi un campo".
class _ElencoCampi extends ConsumerStatefulWidget {
  const _ElencoCampi();

  @override
  ConsumerState<_ElencoCampi> createState() => _ElencoCampiState();
}

class _ElencoCampiState extends ConsumerState<_ElencoCampi> {
  List<Campo>? _campi;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  /// Legge i campi del Gestore dal Control.
  Future<void> _carica() async {
    setState(() => _errore = null);
    try {
      final String? id = ref
          .read(autenticazioneControlProvider)
          .idAccountAutenticato;
      if (id == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final campi = await ref
          .read(gestioneCampiControlProvider)
          .visualizzaCampiGestore(id);
      if (!mounted) return;
      setState(() => _campi = campi);
    } on Object catch (errore) {
      if (!mounted) return;
      setState(() => _errore = _messaggio(errore));
    }
  }

  /// Apre il modulo (nuovo o di modifica) e ricarica l'elenco al ritorno.
  Future<void> _apri({Campo? campo}) async {
    await context.push<void>(
      campo == null ? '/gestore/campi/nuovo' : '/gestore/campi/${campo.id}',
      extra: campo,
    );
    if (mounted) await _carica();
  }

  @override
  Widget build(BuildContext context) {
    if (_errore != null) return _erroreConRiprova(_errore!, _carica);
    final campi = _campi;
    if (campi == null) return const SegnapostoCaricamento();

    final GestioneCampiControl control = ref.read(gestioneCampiControlProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      children: [
        Text('Campi', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'Aggiungi campi e modifica tariffe e orari in qualsiasi momento.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        _titoloSezione(context, 'CAMPI DELLA STRUTTURA'),
        if (campi.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Non hai ancora campi. Aggiungine uno per poter essere '
                'prenotato.',
                key: const Key('dashboard_gestore_nessun_campo'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          )
        else
          Card(
            child: Column(
              children: [
                for (final Campo c in campi)
                  ListTile(
                    key: Key('dashboard_gestore_campo_${c.id}'),
                    title: Text(c.nome),
                    subtitle: Text(
                      '${c.ubicazione}\n'
                      '${_descriviTipologia(c.tipologia)} · '
                      '${_euro(c.tariffaOraria)}/ora · '
                      '${_descriviOrari(control, c)}',
                    ),
                    isThreeLine: true,
                    trailing: Text(
                      control.interpretaOrariDisponibilita(
                                c.orariDisponibilita,
                              ) ==
                              null
                          ? 'INCOMPLETO'
                          : 'PRONTO',
                      style: TextStyle(
                        color:
                            control.interpretaOrariDisponibilita(
                                  c.orariDisponibilita,
                                ) ==
                                null
                            ? ColoriKickly.testoSecondario
                            : ColoriKickly.accento,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => _apri(campo: c),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('dashboard_gestore_aggiungi_campo'),
            onPressed: () => _apri(),
            child: const Text('Aggiungi un campo'),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Modulo del campo (UI_GES_3)
// ---------------------------------------------------------------------------

/// Modulo di creazione o modifica di un campo: nome, indirizzo, tipo di campo
/// (formato di gioco, D33), tariffa e disponibilita' settimanale (una fascia,
/// come `Campo.orariDisponibilita`).
class _ModuloCampo extends ConsumerStatefulWidget {
  const _ModuloCampo({required this.campo});

  /// Campo da modificare; null per un campo nuovo.
  final Campo? campo;

  @override
  ConsumerState<_ModuloCampo> createState() => _ModuloCampoState();
}

class _ModuloCampoState extends ConsumerState<_ModuloCampo> {
  final TextEditingController _nome = TextEditingController();
  final TextEditingController _ubicazione = TextEditingController();
  final TextEditingController _tariffa = TextEditingController();
  int _giornoInizio = 1;
  int _giornoFine = 7;
  int _apertura = 9 * 60;
  int _chiusura = 23 * 60;

  /// Tipologia scelta (`5v5` ... `11v11`); null finche' il Gestore non la
  /// sceglie, anche per i campi creati prima di KCK-395.
  String? _tipologia;
  bool _salvataggio = false;
  String? _erroreGenerale;
  final Map<String, String> _erroriCampo = {};

  @override
  void initState() {
    super.initState();
    final Campo? campo = widget.campo;
    if (campo != null) {
      _nome.text = campo.nome;
      _ubicazione.text = campo.ubicazione;
      _tipologia = campo.tipologia;
      _tariffa.text = campo.tariffaOraria
          .toStringAsFixed(2)
          .replaceAll('.', ',');
      final orari = ref
          .read(gestioneCampiControlProvider)
          .interpretaOrariDisponibilita(campo.orariDisponibilita);
      if (orari != null) {
        _giornoInizio = orari.giornoInizio;
        _giornoFine = orari.giornoFine;
        _apertura = orari.aperturaMinuti;
        _chiusura = orari.chiusuraMinuti;
      }
    }
  }

  @override
  void dispose() {
    _nome.dispose();
    _ubicazione.dispose();
    _tariffa.dispose();
    super.dispose();
  }

  /// Salva il campo tramite il Control; gli errori di validazione restano
  /// accanto al controllo corrispondente.
  Future<void> _salva() async {
    setState(() {
      _salvataggio = true;
      _erroreGenerale = null;
      _erroriCampo.clear();
    });
    try {
      final String? id = ref
          .read(autenticazioneControlProvider)
          .idAccountAutenticato;
      if (id == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final String testoTariffa = _tariffa.text.trim().replaceAll(',', '.');
      await ref
          .read(gestioneCampiControlProvider)
          .salvaCampo(
            gestoreId: id,
            campoId: widget.campo?.id,
            nome: _nome.text,
            ubicazione: _ubicazione.text,
            tariffaOraria: double.tryParse(testoTariffa),
            orari: (
              giornoInizio: _giornoInizio,
              giornoFine: _giornoFine,
              aperturaMinuti: _apertura,
              chiusuraMinuti: _chiusura,
            ),
            tipologia: _tipologia,
          );
      if (!mounted) return;
      context.pop();
    } on DatiCampoNonValidiException catch (errore) {
      if (!mounted) return;
      setState(() => _erroriCampo[errore.campo] = errore.message);
    } on Object catch (errore) {
      if (!mounted) return;
      setState(() => _erroreGenerale = _messaggio(errore));
    } finally {
      if (mounted) setState(() => _salvataggio = false);
    }
  }

  /// Apre il selettore dell'ora per apertura o chiusura.
  Future<void> _scegliOra({required bool apertura}) async {
    final int attuale = apertura ? _apertura : _chiusura;
    final TimeOfDay? scelta = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: attuale ~/ 60, minute: attuale % 60),
      // Orari a 24 ore anche senza localizzazione italiana (come la
      // creazione partita): "18:00" e non "6:00 PM".
      builder: (BuildContext context, Widget? figlio) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: figlio!,
      ),
    );
    if (!mounted || scelta == null) return;
    setState(() {
      final int minuti = scelta.hour * 60 + scelta.minute;
      if (apertura) {
        _apertura = minuti;
      } else {
        _chiusura = minuti;
      }
      _erroriCampo.remove(DatiCampoNonValidiException.campoOrari);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool nuovo = widget.campo == null;
    return Scaffold(
      appBar: AppBar(title: Text(nuovo ? 'Nuovo campo' : widget.campo!.nome)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            _titoloSezione(context, 'DATI DEL CAMPO'),
            TextField(
              key: const Key('modulo_campo_nome'),
              controller: _nome,
              decoration: InputDecoration(
                labelText: 'Denominazione',
                errorText: _erroriCampo[DatiCampoNonValidiException.campoNome],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('modulo_campo_ubicazione'),
              controller: _ubicazione,
              decoration: InputDecoration(
                labelText: 'Indirizzo',
                errorText:
                    _erroriCampo[DatiCampoNonValidiException.campoUbicazione],
              ),
            ),
            const SizedBox(height: 12),
            Text('Tipo di campo', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            _sceltaTipologia(),
            if (_erroriCampo[DatiCampoNonValidiException.campoTipologia] !=
                null)
              _testoErrore(
                _erroriCampo[DatiCampoNonValidiException.campoTipologia]!,
              ),
            _titoloSezione(context, 'TARIFFA'),
            TextField(
              key: const Key('modulo_campo_tariffa'),
              controller: _tariffa,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Costo per ora (€)',
                errorText:
                    _erroriCampo[DatiCampoNonValidiException.campoTariffa],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Kickly trattiene una commissione su ogni prenotazione: '
              'riceverai la tariffa al netto, tramite il fornitore di '
              'pagamento.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            _titoloSezione(context, 'DISPONIBILITÀ SETTIMANALE'),
            Row(
              children: [
                Expanded(
                  child: _sceltaGiorno(
                    'Dal',
                    _giornoInizio,
                    (int g) => setState(() {
                      _giornoInizio = g;
                      _erroriCampo.remove(
                        DatiCampoNonValidiException.campoGiorni,
                      );
                    }),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _sceltaGiorno(
                    'Al',
                    _giornoFine,
                    (int g) => setState(() {
                      _giornoFine = g;
                      _erroriCampo.remove(
                        DatiCampoNonValidiException.campoGiorni,
                      );
                    }),
                  ),
                ),
              ],
            ),
            if (_erroriCampo[DatiCampoNonValidiException.campoGiorni] != null)
              _testoErrore(
                _erroriCampo[DatiCampoNonValidiException.campoGiorni]!,
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const Key('modulo_campo_apertura'),
                    onPressed: _salvataggio
                        ? null
                        : () => _scegliOra(apertura: true),
                    child: Text('Apre ${_hhmm(_apertura)}'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    key: const Key('modulo_campo_chiusura'),
                    onPressed: _salvataggio
                        ? null
                        : () => _scegliOra(apertura: false),
                    child: Text('Chiude ${_hhmm(_chiusura)}'),
                  ),
                ),
              ],
            ),
            if (_erroriCampo[DatiCampoNonValidiException.campoOrari] != null)
              _testoErrore(
                _erroriCampo[DatiCampoNonValidiException.campoOrari]!,
              ),
            const SizedBox(height: 12),
            _riepilogoSettimana(context),
            if (_erroreGenerale != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  _erroreGenerale!,
                  key: const Key('modulo_campo_errore'),
                  style: const TextStyle(color: ColoriKickly.errore),
                ),
              ),
            const SizedBox(height: 24),
            FilledButton(
              key: const Key('modulo_campo_salva'),
              onPressed: _salvataggio ? null : _salva,
              child: _salvataggio
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.black,
                      ),
                    )
                  : const Text('Salva configurazione'),
            ),
          ],
        ),
      ),
    );
  }

  /// Riepilogo della settimana, sul modello della card del mock-up UI_GES_3:
  /// una riga per ognuno dei 7 giorni con la fascia di apertura o "Chiuso"
  /// (il mock-up raggruppa i giorni e ha fasce diverse, escluse da D30).
  ///
  /// Si calcola dai valori scelti nel modulo (non da quelli salvati), cosi'
  /// il Gestore vede subito l'effetto delle modifiche prima di salvare. Il
  /// formato resta a una sola fascia (decisione G di KCK-313, D30): i giorni
  /// fuori dall'intervallo Dal-Al sono chiusi. Se l'intervallo o la fascia non
  /// sono validi il riepilogo non si mostra: l'errore lo da' gia' il Control
  /// al salvataggio.
  Widget _riepilogoSettimana(BuildContext context) {
    if (_giornoInizio > _giornoFine || _apertura >= _chiusura) {
      return const SizedBox.shrink();
    }
    final String fascia = '${_hhmm(_apertura)} – ${_hhmm(_chiusura)}';
    return Card(
      key: const Key('modulo_campo_riepilogo_settimana'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Column(
          children: [
            for (int g = 1; g <= 7; g++) ...[
              if (g > 1) const Divider(height: 1, color: ColoriKickly.bordo),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _nomiGiorni[g - 1],
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    if (g >= _giornoInizio && g <= _giornoFine)
                      Text(fascia)
                    else
                      Text(
                        'Chiuso',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Menu a tendina con i sette giorni.
  Widget _sceltaGiorno(
    String etichetta,
    int valore,
    ValueChanged<int> onChanged,
  ) {
    return DropdownButtonFormField<int>(
      initialValue: valore,
      isExpanded: true,
      decoration: InputDecoration(labelText: etichetta),
      items: [
        for (int g = 1; g <= 7; g++)
          DropdownMenuItem<int>(value: g, child: Text(_nomiGiorni[g - 1])),
      ],
      onChanged: _salvataggio
          ? null
          : (int? g) => g == null ? null : onChanged(g),
    );
  }

  /// Scelta singola della tipologia del campo (UI_GES_3, D33): un chip per
  /// ognuno dei valori di `GestioneCampiControl.tipologieCampo`, con
  /// l'etichetta nel formato "5vs5" dei casi d'uso.
  Widget _sceltaTipologia() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final String tipologia in GestioneCampiControl.tipologieCampo)
          ChoiceChip(
            key: Key('modulo_campo_tipologia_$tipologia'),
            label: Text(_descriviTipologia(tipologia)),
            selected: _tipologia == tipologia,
            showCheckmark: false,
            shape: const StadiumBorder(
              side: BorderSide(color: ColoriKickly.bordo),
            ),
            backgroundColor: ColoriKickly.card,
            selectedColor: ColoriKickly.accento,
            labelStyle: TextStyle(
              color: _tipologia == tipologia
                  ? Colors.black
                  : ColoriKickly.testo,
              fontWeight: FontWeight.w700,
            ),
            onSelected: _salvataggio
                ? null
                : (bool selezionata) => setState(() {
                    _tipologia = selezionata ? tipologia : null;
                    _erroriCampo.remove(
                      DatiCampoNonValidiException.campoTipologia,
                    );
                  }),
          ),
      ],
    );
  }

  /// Errore di validazione sotto un controllo.
  Widget _testoErrore(String messaggio) => Padding(
    padding: const EdgeInsets.only(left: 4, top: 6),
    child: Text(
      messaggio,
      style: const TextStyle(color: ColoriKickly.errore, fontSize: 12),
    ),
  );
}

// ---------------------------------------------------------------------------
// Prenotazioni e accrediti (UI_GES_4)
// ---------------------------------------------------------------------------

/// Totali, agenda per giorno e movimenti degli accrediti del Gestore
/// (KCK-396: l'agenda separa le prossime prenotazioni dai movimenti passati).
class _Accrediti extends ConsumerStatefulWidget {
  const _Accrediti();

  @override
  ConsumerState<_Accrediti> createState() => _AccreditiState();
}

class _AccreditiState extends ConsumerState<_Accrediti>
    with _RicaricaQuandoVisibile<_Accrediti> {
  List<Transazione>? _movimenti;
  List<_VocePrenotazione> _prenotazioni = const [];
  double _accreditato = 0;
  double _inAttesa = 0;
  String? _errore;

  @override
  void initState() {
    super.initState();
    _carica();
  }

  @override
  Future<void> ricaricaInSilenzio() => _carica();

  /// Legge il riepilogo degli accrediti dal Control.
  Future<void> _carica() async {
    setState(() => _errore = null);
    try {
      final String? id = ref
          .read(autenticazioneControlProvider)
          .idAccountAutenticato;
      if (id == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final riepilogo = await ref
          .read(gestioneTransazioniControlProvider)
          .riepilogoAccrediti(id);
      final prenotazioni = await ref
          .read(gestionePartitaControlProvider)
          .visualizzaPrenotazioniGestore(id);
      if (!mounted) return;
      setState(() {
        _prenotazioni = prenotazioni;
        _movimenti = riepilogo.movimenti;
        _accreditato = riepilogo.totaleAccreditato;
        _inAttesa = riepilogo.totaleInAttesa;
      });
    } on Object catch (errore) {
      if (!mounted) return;
      setState(() => _errore = _messaggio(errore));
    }
  }

  /// Agenda personale del Gestore: le prossime prenotazioni raggruppate per
  /// giorno ("Oggi", "Domani", "Sabato 12 dicembre"), ogni giorno con i suoi
  /// slot in ordine di orario. Ogni slot usa la stessa riga dei movimenti
  /// (stato dell'accredito e importo), con il solo orario nel titolo: cosi'
  /// ogni prenotazione compare una volta sola, nell'agenda se deve ancora
  /// finire e nei movimenti se e' passata o annullata. Solo presentazione: i
  /// dati sono quelli di visualizzaPrenotazioniGestore e riepilogoAccrediti.
  List<Widget> _agenda(
    BuildContext context,
    List<_VocePrenotazione> agenda,
    List<Transazione> accrediti,
    DateTime adesso,
  ) {
    if (agenda.isEmpty) {
      return [
        Text(
          'Nessuna prenotazione in programma.',
          key: const Key('dashboard_gestore_agenda_vuota'),
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ];
    }
    final DateTime oggi = _giorno(adesso);
    return [
      for (final MapEntry<DateTime, List<_VocePrenotazione>> gruppo
          in _raggruppaPerGiorno(agenda, oggi).entries) ...[
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 6),
          child: Text(
            _etichettaGiorno(gruppo.key, oggi),
            key: Key(
              'dashboard_gestore_agenda_giorno_'
              '${gruppo.key.year}'
              '${gruppo.key.month.toString().padLeft(2, '0')}'
              '${gruppo.key.day.toString().padLeft(2, '0')}',
            ),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        for (final _VocePrenotazione v in gruppo.value)
          _RigaPrenotazione(
            voce: v,
            accredito: accrediti
                .where((Transazione t) => t.prenotazioneId == v.prenotazione.id)
                .firstOrNull,
            soloOrario: true,
          ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (_errore != null) return _erroreConRiprova(_errore!, _carica);
    final movimenti = _movimenti;
    if (movimenti == null) {
      return const SegnapostoCaricamento();
    }
    // Agenda: prenotazioni non ancora finite e non annullate, per inizio.
    final DateTime adesso = DateTime.now();
    final List<_VocePrenotazione> agenda = _prenotazioni
        .where(
          (_VocePrenotazione v) =>
              v.prenotazione.statoBlocco != StatoBlocco.liberato &&
              v.fine.isAfter(adesso),
        )
        .toList();
    // Movimenti: le prenotazioni passate o annullate, dalla piu' recente.
    // Quelle dell'agenda mostrano gia' il proprio accredito nella riga.
    final List<_VocePrenotazione> prenotazioniMovimenti = _prenotazioni.reversed
        .where((_VocePrenotazione v) => !agenda.contains(v))
        .toList();
    return RefreshIndicator(
      onRefresh: _carica,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        children: [
          Text(
            'Prenotazioni e accrediti',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('In attesa di accredito'),
                      Text(_euro(_inAttesa)),
                    ],
                  ),
                  const Divider(height: 24, color: ColoriKickly.bordo),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Accreditato a te',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        _euro(_accreditato),
                        key: const Key('dashboard_gestore_totale_accreditato'),
                        style: const TextStyle(
                          color: ColoriKickly.accento,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          KeyedSubtree(
            key: const Key('dashboard_gestore_agenda'),
            child: _titoloSezione(context, 'AGENDA'),
          ),
          ..._agenda(context, agenda, movimenti, adesso),
          _titoloSezione(context, 'MOVIMENTI RECENTI'),
          if (movimenti.isEmpty && prenotazioniMovimenti.isEmpty)
            Text(
              'Nessun movimento per ora.',
              key: const Key('dashboard_gestore_nessun_movimento'),
              style: Theme.of(context).textTheme.bodySmall,
            )
          else ...[
            // Ogni prenotazione con il proprio accredito (dalla piu' recente).
            for (final _VocePrenotazione v in prenotazioniMovimenti)
              _RigaPrenotazione(
                voce: v,
                accredito: movimenti
                    .where(
                      (Transazione t) => t.prenotazioneId == v.prenotazione.id,
                    )
                    .firstOrNull,
              ),
            // Accrediti la cui prenotazione non e' leggibile: restano visibili.
            for (final Transazione t in movimenti.where(
              (Transazione t) => !_prenotazioni.any(
                (_VocePrenotazione v) => v.prenotazione.id == t.prenotazioneId,
              ),
            ))
              _RigaAccredito(transazione: t),
          ],
          const SizedBox(height: 12),
          Text(
            'Gli accrediti sono disposti dal fornitore di pagamento al netto '
            'della commissione, dopo la conferma della partita.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Carta di una prenotazione della Home (UI_GES_2): giorno e ora, stato, campo,
/// durata e netto per il Gestore.
class _CartaPrenotazione extends StatelessWidget {
  const _CartaPrenotazione({required this.voce});

  final _VocePrenotazione voce;

  @override
  Widget build(BuildContext context) {
    final String stato = voce.prenotazione.statoBlocco;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    _quando(voce.inizio),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _etichettaStato(stato),
                  style: TextStyle(
                    color: _coloreStato(stato),
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${voce.campo.nome} · ${_minuti(voce)} minuti',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text('Netto per te: ${_euro(voce.prenotazione.nettoGestore)}'),
          ],
        ),
      ),
    );
  }
}

/// Riga di una prenotazione in "Prenotazioni e accrediti" (UI_GES_4): slot,
/// campo, stato dell'accredito e importo.
///
/// Con un [accredito] completato mostra "ACCREDITATO" e l'importo accreditato;
/// senza accredito (quote ancora in corso o slot confermato in attesa di
/// accredito) mostra "IN ATTESA" e il netto previsto; se lo slot e' liberato
/// la prenotazione e' "ANNULLATA" a zero euro.
class _RigaPrenotazione extends StatelessWidget {
  const _RigaPrenotazione({
    required this.voce,
    this.accredito,
    this.soloOrario = false,
  });

  final _VocePrenotazione voce;
  final Transazione? accredito;

  /// Nell'agenda il giorno e' gia' nell'intestazione: il titolo mostra solo
  /// l'orario di inizio e fine ("21:00 – 22:00 · Campo 2").
  final bool soloOrario;

  @override
  Widget build(BuildContext context) {
    final Prenotazione p = voce.prenotazione;
    final Transazione? a = accredito;
    final String etichetta;
    final Color colore;
    final double importo;
    final String dettaglio;
    if (p.statoBlocco == StatoBlocco.liberato) {
      etichetta = 'ANNULLATA';
      colore = ColoriKickly.errore;
      importo = 0;
      dettaglio = 'Slot liberato';
    } else if (a != null && a.stato == StatoTransazione.completata) {
      etichetta = 'ACCREDITATO';
      colore = ColoriKickly.accento;
      importo = a.importo;
      dettaglio = 'Partita confermata';
    } else if (a != null && a.stato == StatoTransazione.fallita) {
      etichetta = 'NON RIUSCITO';
      colore = ColoriKickly.errore;
      importo = a.importo;
      dettaglio = 'Partita confermata';
    } else {
      etichetta = 'IN ATTESA';
      colore = ColoriKickly.testoSecondario;
      importo = p.nettoGestore;
      dettaglio = p.statoBlocco == StatoBlocco.confermato
          ? 'Partita confermata'
          : 'Quote in corso';
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          soloOrario
              ? '${_orario(voce.inizio)} – ${_orario(voce.fine)} · '
                    '${voce.campo.nome}'
              : '${_quando(voce.inizio, breve: true)} · ${voce.campo.nome}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '$dettaglio · ${_minuti(voce)} minuti',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _euro(importo),
              style: TextStyle(color: colore, fontWeight: FontWeight.w700),
            ),
            Text(etichetta, style: TextStyle(color: colore, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Riga di un accredito: data, importo e stato.
class _RigaAccredito extends StatelessWidget {
  const _RigaAccredito({required this.transazione});

  final Transazione transazione;

  @override
  Widget build(BuildContext context) {
    final String stato = switch (transazione.stato) {
      StatoTransazione.completata => 'ACCREDITATO',
      StatoTransazione.inAttesa => 'IN ATTESA',
      _ => 'NON RIUSCITO',
    };
    final Color colore = switch (transazione.stato) {
      StatoTransazione.completata => ColoriKickly.accento,
      StatoTransazione.inAttesa => ColoriKickly.testoSecondario,
      _ => ColoriKickly.errore,
    };
    final DateTime? data = transazione.dataEsito?.toLocal();
    final String quando = data == null
        ? 'Data non ancora disponibile'
        : '${data.day.toString().padLeft(2, '0')}/'
              '${data.month.toString().padLeft(2, '0')}/${data.year}';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text('Accredito · $quando'),
        subtitle: Text(stato, style: TextStyle(color: colore, fontSize: 12)),
        trailing: Text(
          _euro(transazione.importo),
          style: TextStyle(color: colore, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
