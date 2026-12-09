// Boundary della dashboard di una Lega (RF_LEG_4, UI_LEG_3).
//
// Ordine delle chiamate: DashboardLega -> GestioneLegaControl
// .visualizzaDashboardLega -> LegaRepository e GestionePartitaControl;
// per creare una partita: DashboardLega -> GestioneCampiControl
// .visualizzaCampi -> FormCreazionePartita.
// Per aprire una partita della lega (prossimo match o storico) non c'e' un
// sequence diagram: DashboardLega -> GestionePartitaControl
// .visualizzaDettaglioPartita -> PartitaRepository, PrenotazioneRepository e
// GestioneCampiControl -> DettaglioPartita, da cui il membro risponde all'RSVP
// (UC_PAR_2). E' lo stesso percorso della Dashboard delle partite.
// Non usa dati statici o l'extra della rotta come fonte della dashboard.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/provider/gestione_partita_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../../core/widget/segnaposto_caricamento.dart';
import '../domain/gestione_lega_control.dart';
import '../domain/lega.dart';
import '../../partite/domain/partita.dart';

/// Dati minimi dei membri mostrati nella dashboard.
typedef _MembroLegaDashboard = ({
  String idGiocatore,
  String nome,
  String cognome,
  bool amministratore,
});

/// Dati restituiti dal Control per la dashboard della Lega.
typedef _DatiDashboardLega = ({
  Lega lega,
  List<_MembroLegaDashboard> membri,
  bool amministratore,
  List<Partita> prossimePartite,
  List<Partita> storico,
});

/// Mostra le informazioni, i membri e le partite della Lega (RF_LEG_4).
///
/// [lega] è mantenuta per compatibilità con il builder della rotta, ma i dati
/// mostrati e passati alle schermate successive provengono dal Control.
class DashboardLega extends ConsumerStatefulWidget {
  /// Crea la dashboard della Lega identificata da [idLega].
  const DashboardLega({required this.idLega, this.lega, super.key});

  /// Identificativo della Lega nella rotta `/leghe/:id`.
  final String idLega;

  /// Lega eventualmente passata dalla rotta; non è fonte dei dati mostrati.
  final Lega? lega;

  @override
  /// Crea lo stato che carica e conserva i dati della dashboard.
  ConsumerState<DashboardLega> createState() => _DashboardLegaState();
}

/// Stato della dashboard: caricamento, errori, permessi e operazioni GUI.
class _DashboardLegaState extends ConsumerState<DashboardLega> {
  _DatiDashboardLega? _dati;
  DashboardLegaNonVisibileException? _legaNonVisibile;
  String? _erroreCaricamento;
  bool _caricamento = true;
  bool _creazioneInCorso = false;
  String? _erroreCreazione;
  bool _rigenerazioneInvitoInCorso = false;
  String? _erroreRigenerazioneInvito;

  /// Id della partita di cui si sta leggendo il dettaglio (blocca il doppio
  /// tocco), null se nessuna.
  String? _partitaInApertura;

  @override
  /// Carica i dati autorevoli della Lega all'apertura della schermata.
  void initState() {
    super.initState();
    _caricaDashboard();
  }

  @override
  /// Ricarica i dati quando la rotta riutilizza la dashboard con parametri nuovi.
  void didUpdateWidget(covariant DashboardLega oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.idLega != widget.idLega || oldWidget.lega != widget.lega) {
      _caricaDashboard();
    }
  }

  /// Legge la dashboard dal Control e memorizza lo stato da mostrare.
  ///
  /// Gli errori applicativi sono esposti con il relativo messaggio e possono
  /// essere ritentati; le eccezioni di accesso decidono invece se mostrare
  /// l'adesione pubblica o il messaggio per la Lega privata.
  Future<void> _caricaDashboard() async {
    setState(() {
      _caricamento = true;
      _erroreCaricamento = null;
      _legaNonVisibile = null;
    });

    try {
      final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
      if (idGiocatore == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }

      final _DatiDashboardLega dati = await ref
          .read(gestioneLegaControlProvider)
          .visualizzaDashboardLega(
            idLega: widget.idLega,
            idGiocatore: idGiocatore,
          );
      if (!mounted) return;
      setState(() {
        _dati = dati;
        _caricamento = false;
      });
    } on DashboardLegaNonVisibileException catch (errore) {
      if (!mounted) return;
      setState(() {
        _legaNonVisibile = errore;
        _caricamento = false;
      });
    } on AppException catch (errore) {
      _mostraErroreCaricamento(errore.message);
    } finally {
      if (mounted && _caricamento) {
        setState(() => _caricamento = false);
      }
    }
  }

  /// Conclude il caricamento con un messaggio di errore ritentabile.
  void _mostraErroreCaricamento(String messaggio) {
    if (!mounted) return;
    setState(() {
      _erroreCaricamento = messaggio;
      _caricamento = false;
    });
  }

  @override
  /// Mostra lo stato corrente senza duplicare la shell di navigazione.
  Widget build(BuildContext context) {
    if (_caricamento) {
      return const SafeArea(child: SegnapostoCaricamento(numeroCard: 4));
    }
    if (_legaNonVisibile case final DashboardLegaNonVisibileException errore) {
      return _schermataLegaNonVisibile(errore);
    }
    if (_erroreCaricamento case final String errore) {
      return _schermataErrore(errore);
    }

    final _DatiDashboardLega? dati = _dati;
    if (dati == null) {
      return _schermataErrore(AppException.unexpected().message);
    }
    return _contenutoDashboard(dati);
  }

  /// Mostra l'azione d'adesione per una Lega pubblica o l'avviso per una privata.
  Widget _schermataLegaNonVisibile(DashboardLegaNonVisibileException errore) {
    if (!errore.legaPubblica) {
      return const SafeArea(
        child: Center(child: Text('Lega privata: serve un invito')),
      );
    }
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Unisciti alla lega per vederne la dashboard'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.push('/leghe/unisciti'),
                child: const Text('Unisciti alla lega'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mostra un errore di caricamento e permette di ripetere la richiesta.
  Widget _schermataErrore(String messaggio) {
    return SafeArea(
      child: Center(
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
              const SizedBox(height: 8),
              TextButton(
                onPressed: _caricaDashboard,
                child: const Text('Riprova'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Compone il contenuto della dashboard secondo UI_LEG_3 e le direttive PM.
  Widget _contenutoDashboard(_DatiDashboardLega dati) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _intestazione(dati),
          const SizedBox(height: 16),
          if (dati.amministratore) ...[
            _cardInvito(dati.lega),
            const SizedBox(height: 12),
          ],
          _cardMembri(dati.membri),
          const SizedBox(height: 12),
          _cardProssimaPartita(dati.prossimePartite),
          const SizedBox(height: 12),
          _cardStorico(dati.storico),
          const SizedBox(height: 12),
          _sezioneCreaPartita(),
        ],
      ),
    );
  }

  /// Mostra il nome della Lega e i comandi di ritorno e modifica.
  Widget _intestazione(_DatiDashboardLega dati) {
    return Row(
      children: [
        IconButton(
          tooltip: 'Indietro',
          onPressed: () => context.pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        Expanded(
          child: Text(
            dati.lega.nome,
            style: Theme.of(context).textTheme.titleLarge,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (dati.amministratore)
          TextButton(
            onPressed: () => _apriModifica(dati.lega),
            child: const Text('Modifica'),
          ),
      ],
    );
  }

  /// Mostra codice, scadenza e azioni di copia dell'invito della Lega.
  Widget _cardInvito(Lega lega) {
    final String? codice = lega.codiceInvito;
    final bool codiceDisponibile = codice != null && codice.isNotEmpty;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'CODICE INVITO',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 8),
            Text(
              codiceDisponibile ? codice : 'Codice non disponibile',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(_testoScadenza(lega.scadenzaCodiceInvito)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: codiceDisponibile
                        ? () => _condividiLink(codice)
                        : null,
                    child: const Text('Condividi link'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: codiceDisponibile
                        ? () => _copiaCodice(codice)
                        : null,
                    child: const Text('Copia codice'),
                  ),
                ),
              ],
            ),
            if (_erroreRigenerazioneInvito != null) ...[
              const SizedBox(height: 8),
              Text(
                _erroreRigenerazioneInvito!,
                style: const TextStyle(color: ColoriKickly.errore),
              ),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _rigenerazioneInvitoInCorso
                    ? null
                    : _rigeneraCodiceInvito,
                child: _rigenerazioneInvitoInCorso
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Rigenera codice'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Chiede al Control un nuovo invito e aggiorna la card con i dati salvati.
  Future<void> _rigeneraCodiceInvito() async {
    final _DatiDashboardLega? dati = _dati;
    if (dati == null || _rigenerazioneInvitoInCorso) return;

    setState(() {
      _rigenerazioneInvitoInCorso = true;
      _erroreRigenerazioneInvito = null;
    });

    try {
      final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
      if (idGiocatore == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final Lega legaAggiornata = await ref
          .read(gestioneLegaControlProvider)
          .rigeneraCodiceInvito(widget.idLega, idGiocatore);
      if (!mounted) return;
      setState(() {
        _dati = (
          lega: legaAggiornata,
          membri: dati.membri,
          amministratore: dati.amministratore,
          prossimePartite: dati.prossimePartite,
          storico: dati.storico,
        );
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Codice invito rigenerato')));
    } on AppException catch (errore) {
      if (!mounted) return;
      setState(() => _erroreRigenerazioneInvito = errore.message);
    } finally {
      if (mounted) {
        setState(() => _rigenerazioneInvitoInCorso = false);
      }
    }
  }

  /// Restituisce la dicitura della scadenza usando la data fornita dalla Lega.
  String _testoScadenza(DateTime? scadenza) {
    if (scadenza == null) return 'Scadenza non disponibile';
    final int giorni = scadenza.difference(DateTime.now()).inDays;
    if (giorni < 0) return 'Codice invito scaduto';
    return 'Scade tra $giorni giorni';
  }

  /// Copia il codice negli appunti e offre la conferma all'utente.
  Future<void> _copiaCodice(String? codice) async {
    if (codice == null || codice.isEmpty) return;
    await _copiaTesto(codice, 'Codice copiato');
  }

  /// Compone e copia il link d'invito usando il codice mostrato nella scheda.
  Future<void> _condividiLink(String? codice) async {
    if (codice == null || codice.isEmpty) return;
    await _copiaTesto(
      '$indirizzoBaseInvito#/lega/invito/$codice',
      'Link copiato',
    );
  }

  /// Scrive il testo negli appunti e segnala l'esito con uno SnackBar.
  Future<void> _copiaTesto(String testo, String conferma) async {
    try {
      await Clipboard.setData(ClipboardData(text: testo));
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(conferma)));
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile copiare negli appunti')),
      );
    }
  }

  /// Apre il modulo di modifica passando la Lega appena letta dal Control.
  Future<void> _apriModifica(Lega lega) async {
    await context.push<void>('/leghe/${lega.id}/modifica', extra: lega);
  }

  /// Mostra il numero e i nomi dei membri con il solo badge ADMIN previsto.
  Widget _cardMembri(List<_MembroLegaDashboard> membri) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('MEMBRI', style: Theme.of(context).textTheme.labelMedium),
                Text(
                  '${membri.length} ${membri.length == 1 ? 'membro' : 'membri'}',
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final _MembroLegaDashboard membro in membri)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text('${membro.nome} ${membro.cognome}')),
                    if (membro.amministratore)
                      const Text(
                        'ADMIN',
                        style: TextStyle(
                          color: ColoriKickly.testoSecondario,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Mostra la prima partita futura o lo stato vuoto della sezione.
  Widget _cardProssimaPartita(List<Partita> prossimePartite) {
    final Partita? prossima = prossimePartite.firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PROSSIMO MATCH',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 16),
            if (prossima == null)
              const Center(child: Text('Nessuna partita in programma'))
            else
              _voceApribile(
                prossima,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      Center(
                        child: Text(
                          _formattaDataOra(prossima.dataOra),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Center(
                        child: Text(
                          prossima.tipologia.replaceFirst('v', 'vs'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Mostra lo storico delle sole partite concluse fornito dal Control.
  Widget _cardStorico(List<Partita> storico) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('STORICO', style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            if (storico.isEmpty)
              const Text('Nessuna partita conclusa')
            else
              for (final Partita partita in storico)
                _voceApribile(
                  partita,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(_formattaDataOra(partita.dataOra)),
                        ),
                        Text(partita.tipologia.replaceFirst('v', 'vs')),
                      ],
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  /// Rende toccabile la voce di una partita della lega per aprirne il
  /// dettaglio (UI_PAR_4), dove il membro conferma o ritira la presenza.
  ///
  /// Mentre un dettaglio si sta aprendo le voci non rispondono al tocco, cosi'
  /// un doppio tocco non apre due schermate.
  Widget _voceApribile(Partita partita, {required Widget child}) {
    return InkWell(
      key: Key('dashboard_lega_partita_${partita.id}'),
      borderRadius: BorderRadius.circular(8),
      onTap: _partitaInApertura == null ? () => _apriPartita(partita) : null,
      child: child,
    );
  }

  /// Apre il dettaglio della partita scelta, come la Dashboard delle partite.
  ///
  /// Il Control rilegge partita, prenotazione e campo (lo stato mostrato qui
  /// puo' essere vecchio); al ritorno la dashboard si ricarica perche'
  /// l'RSVP puo' aver cambiato lo stato della partita. Gli errori del Control
  /// compaiono in uno SnackBar e la voce torna toccabile.
  Future<void> _apriPartita(Partita partita) async {
    if (_partitaInApertura != null) return;
    setState(() => _partitaInApertura = partita.id);
    try {
      final dati = await ref
          .read(gestionePartitaControlProvider)
          .visualizzaDettaglioPartita(partita.id);
      if (!mounted) return;
      setState(() => _partitaInApertura = null);
      await context.push<Object?>(
        '/partite/${dati.partita.id}',
        extra: <String, Object?>{
          'partita': dati.partita,
          'campo': dati.campo,
          'tariffaOraria': dati.tariffaOraria,
          'quotaIndividuale': dati.quotaIndividuale,
          'nomeLega': _dati?.lega.nome,
        },
      );
      if (mounted) await _caricaDashboard();
    } on AppException catch (errore) {
      _avvisaErroreApertura(errore.message);
    } on Object {
      _avvisaErroreApertura(AppException.unexpected().message);
    }
  }

  /// Avvisa che il dettaglio non si e' aperto e rimette le voci utilizzabili.
  void _avvisaErroreApertura(String messaggio) {
    if (!mounted) return;
    setState(() => _partitaInApertura = null);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(messaggio)));
  }

  /// Formatta data e ora della partita tramite le localizzazioni Flutter.
  String _formattaDataOra(DateTime dataOra) {
    final MaterialLocalizations localizzazioni = MaterialLocalizations.of(
      context,
    );
    final String data = localizzazioni.formatMediumDate(dataOra);
    final String ora = localizzazioni.formatTimeOfDay(
      TimeOfDay.fromDateTime(dataOra),
    );
    return '$data · $ora';
  }

  /// Mostra la creazione di una partita con i relativi caricamento ed errore.
  Widget _sezioneCreaPartita() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_erroreCreazione != null) ...[
          Text(
            _erroreCreazione!,
            style: const TextStyle(color: ColoriKickly.errore),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _creazioneInCorso ? null : _creaPartita,
              child: const Text('Riprova'),
            ),
          ),
        ],
        OutlinedButton(
          onPressed: _creazioneInCorso ? null : _creaPartita,
          child: _creazioneInCorso
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                )
              : const Text('Crea partita di lega'),
        ),
      ],
    );
  }

  /// Carica i campi e apre il form solo quando la lettura del Control riesce.
  Future<void> _creaPartita() async {
    final _DatiDashboardLega? dati = _dati;
    if (dati == null || _creazioneInCorso) return;
    setState(() {
      _creazioneInCorso = true;
      _erroreCreazione = null;
    });

    try {
      final campi = await ref
          .read(gestioneCampiControlProvider)
          .visualizzaCampi();
      if (!mounted) return;
      await context.push<void>(
        '/partite/nuova',
        extra: <String, Object?>{
          'gestionePartitaControl': ref.read(gestionePartitaControlProvider),
          'campi': campi,
          'legaId': widget.idLega,
          'nomeLega': dati.lega.nome,
        },
      );
      // Al ritorno dalla creazione la nuova partita compare in PROSSIMO MATCH.
      if (mounted) await _caricaDashboard();
    } on AppException catch (errore) {
      _mostraErroreCreazione(errore.message);
    } finally {
      if (mounted) {
        setState(() => _creazioneInCorso = false);
      }
    }
  }

  /// Memorizza l'errore di caricamento campi senza aprire il form.
  void _mostraErroreCreazione(String messaggio) {
    if (!mounted) return;
    setState(() => _erroreCreazione = messaggio);
  }
}
