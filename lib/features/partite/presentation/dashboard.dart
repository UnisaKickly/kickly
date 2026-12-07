// Boundary Dashboard della tabella degli oggetti del RAD (§3.4.4.1.1):
// "mostra la schermata principale dopo il login e permette l'accesso alle
// proprie partite e alle partite pubbliche disponibili (bacheca)".
//
// Una sola classe per le due sezioni che mostrano gli stessi dati: "Home"
// (UI_6) e "Partite" (UI_PAR_1). La barra di navigazione e l'intestazione
// KICKLY le fornisce la shell di KCK-364.
//
// Ordine delle chiamate (D4, KCK-367; non c'e' un sequence diagram):
// - caricamento: Dashboard -> GestionePartitaControl.visualizzaMiePartite
//   e visualizzaPartitePubbliche -> PartitaRepository /
//   PartecipazioneRepository;
// - stato personale: Dashboard -> GestioneTransazioniControl
//   .leggiQuotaGiocatore / .pagamentoInVerifica -> QuotaRepository /
//   TransazioneRepository;
// - apertura di una partita: Dashboard -> GestionePartitaControl
//   .visualizzaDettaglioPartita (rilegge partita, campo e importi) -> rotta
//   /partite/:id;
// - "Crea partita": Dashboard -> GestioneCampiControl.visualizzaCampi ->
//   rotta /partite/nuova (KCK-314).
// La GUI chiama solo i Control tramite i provider di lib/core/provider (DG9).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/provider/gestione_partita_provider.dart';
import '../../../core/provider/gestione_transazioni_provider.dart';
import '../../../core/provider/registrazione_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../../core/widget/segnaposto_caricamento.dart';
import '../../pagamenti/domain/quota.dart';
import '../../strutture/domain/campo.dart';
import '../../utenza/domain/account.dart';
import '../../utenza/domain/giocatore.dart';
import '../domain/partita.dart';

/// Sezione della Dashboard mostrata dalla shell di navigazione.
enum _Sezione { home, partite }

/// Filtro della sezione "Partite" (UI_PAR_1).
enum _Filtro { inProgramma, disputate }

/// Etichette dello stato personale mostrate accanto a ogni partita.
enum _StatoPersonalePartita {
  partecipo('Partecipo'),
  nonPartecipo('Non partecipo'),
  daPagare('Da pagare'),
  pagato('Pagato'),
  pagamentoInVerifica('Pagamento in verifica');

  const _StatoPersonalePartita(this.etichetta);

  final String etichetta;
}

/// Schermata principale con le partite del Giocatore e le partite pubbliche.
class Dashboard extends ConsumerStatefulWidget {
  /// Sezione "Home" (UI_6): card del Giocatore, "Le mie partite" e "Partite
  /// aperte vicino a te".
  const Dashboard.home({super.key}) : _sezione = _Sezione.home;

  /// Sezione "Partite" (UI_PAR_1): "Crea partita", filtri "In programma" e
  /// "Disputate", partite del Giocatore e partite pubbliche.
  const Dashboard.partite({super.key}) : _sezione = _Sezione.partite;

  final _Sezione _sezione;

  @override
  /// Crea lo stato che conserva elenchi, caricamento ed errori.
  ConsumerState<Dashboard> createState() => _DashboardState();
}

/// Stato della Dashboard: elenchi letti dal Control, caricamento ed errori.
class _DashboardState extends ConsumerState<Dashboard> {
  /// Partite del Giocatore (organizzate o con presenza confermata), per data
  /// crescente; null finche' non sono caricate.
  List<Partita>? _miePartite;

  /// Partite pubbliche aperte, per data crescente; null finche' non sono
  /// caricate.
  List<Partita>? _pubbliche;

  /// Stato RSVP e della quota per le partite attualmente caricate.
  Map<String, _StatoPersonalePartita> _statiPersonali = const {};

  /// Account del Giocatore per la card della Home; null se non letto.
  Giocatore? _giocatore;

  /// Id del Giocatore autenticato, per riconoscere le partite organizzate.
  String? _idGiocatore;

  /// True mentre gli elenchi si caricano la prima volta o dopo "Riprova".
  bool _caricamento = true;

  /// Messaggio dell'ultimo errore di caricamento degli elenchi.
  String? _errore;

  /// True mentre si caricano i campi per aprire "Crea partita".
  bool _aperturaCreazione = false;

  /// Errore del caricamento dei campi, mostrato sopra "Crea partita".
  String? _erroreCreazione;

  /// Id della partita di cui si sta leggendo il dettaglio (blocca il doppio
  /// tocco), null se nessuna.
  String? _partitaInApertura;

  /// Filtro scelto nella sezione "Partite".
  _Filtro _filtro = _Filtro.inProgramma;

  @override
  /// Carica gli elenchi appena la schermata si apre.
  void initState() {
    super.initState();
    _carica();
  }

  /// Legge dal Control le partite, il relativo stato personale e, nella Home,
  /// il nome del Giocatore, poi aggiorna la schermata.
  ///
  /// Con [conIndicatore] false (aggiornamento dopo un ritorno o "tira per
  /// aggiornare") gli elenchi gia' mostrati restano visibili finche' i nuovi
  /// non arrivano. In caso di errore mostra il messaggio del Control e
  /// "Riprova", che richiama questo metodo.
  Future<void> _carica({bool conIndicatore = true}) async {
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    if (conIndicatore) {
      setState(() {
        _caricamento = true;
        _errore = null;
      });
    }
    try {
      if (idGiocatore == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final control = ref.read(gestionePartitaControlProvider);
      final List<List<Partita>> elenchi = await Future.wait([
        control.visualizzaMiePartite(idGiocatore),
        control.visualizzaPartitePubbliche(),
      ]);
      final Map<String, _StatoPersonalePartita> statiPersonali =
          await _caricaStatiPersonali(
            mie: elenchi[0],
            pubbliche: elenchi[1],
            idGiocatore: idGiocatore,
          );
      final Giocatore? giocatore = widget._sezione == _Sezione.home
          ? await _leggiGiocatore()
          : null;
      if (!mounted) return;
      setState(() {
        _idGiocatore = idGiocatore;
        _miePartite = elenchi[0];
        _pubbliche = elenchi[1];
        _statiPersonali = statiPersonali;
        _giocatore = giocatore;
        _caricamento = false;
        _errore = null;
      });
    } on AppException catch (errore) {
      _mostraErrore(errore.message);
    } on Object {
      _mostraErrore(AppException.unexpected().message);
    }
  }

  /// Calcola un'etichetta per ogni partita: le mie partite sono quelle
  /// organizzate o con RSVP confermato; per queste legge quota e pagamento.
  Future<Map<String, _StatoPersonalePartita>> _caricaStatiPersonali({
    required List<Partita> mie,
    required List<Partita> pubbliche,
    required String idGiocatore,
  }) async {
    final Set<String> mieIds = {for (final Partita partita in mie) partita.id};
    final Set<String> statiInElenco = {
      StatoPartita.aperta,
      StatoPartita.completa,
      StatoPartita.confermata,
      if (widget._sezione == _Sezione.partite) StatoPartita.conclusa,
    };
    final DateTime adesso = DateTime.now();
    final List<Partita> mieInElenco = mie
        .where(
          (Partita partita) =>
              statiInElenco.contains(partita.stato) &&
              (partita.stato == StatoPartita.conclusa ||
                  _ancoraDaGiocare(partita, adesso)),
        )
        .toList();
    final List<Partita> pubblicheNonMie = pubbliche
        .where((Partita partita) => !mieIds.contains(partita.id))
        .toList();
    final List<Partita> mieVisibili = widget._sezione == _Sezione.home
        ? mieInElenco.take(3).toList()
        : mieInElenco;
    final List<Partita> pubblicheVisibili = widget._sezione == _Sezione.home
        ? pubblicheNonMie.take(3).toList()
        : pubblicheNonMie;
    final Map<String, Partita> visibili = {
      for (final Partita partita in [...mieVisibili, ...pubblicheVisibili])
        partita.id: partita,
    };
    final controlloPagamenti = ref.read(gestioneTransazioniControlProvider);
    final List<MapEntry<String, _StatoPersonalePartita>> stati =
        await Future.wait(
          visibili.values.map((Partita partita) async {
            if (!mieIds.contains(partita.id)) {
              return MapEntry(partita.id, _StatoPersonalePartita.nonPartecipo);
            }

            final Quota? quota = await controlloPagamenti.leggiQuotaGiocatore(
              partitaId: partita.id,
              idGiocatore: idGiocatore,
            );
            if (quota == null) {
              return MapEntry(partita.id, _StatoPersonalePartita.partecipo);
            }

            switch (quota.statoVersamento) {
              case StatoVersamento.versata:
                return MapEntry(partita.id, _StatoPersonalePartita.pagato);
              case StatoVersamento.daVersare:
                final bool inVerifica = await controlloPagamenti
                    .pagamentoInVerifica(quota.id);
                return MapEntry(
                  partita.id,
                  inVerifica
                      ? _StatoPersonalePartita.pagamentoInVerifica
                      : _StatoPersonalePartita.daPagare,
                );
              case StatoVersamento.rimborsata:
                return MapEntry(partita.id, _StatoPersonalePartita.partecipo);
              default:
                throw StateError(
                  'Stato versamento non riconosciuto: '
                  '${quota.statoVersamento}',
                );
            }
          }),
        );
    return Map<String, _StatoPersonalePartita>.fromEntries(stati);
  }

  /// Legge il Giocatore autenticato per la card della Home.
  ///
  /// Un errore qui non blocca la schermata: senza card si vedono comunque le
  /// partite.
  Future<Giocatore?> _leggiGiocatore() async {
    try {
      final Account? account = await ref
          .read(registrazioneControlProvider)
          .accountAutenticato();
      return account is Giocatore ? account : null;
    } on Object {
      return null;
    }
  }

  /// Toglie il caricamento e mostra l'errore, se la schermata e' aperta.
  void _mostraErrore(String messaggio) {
    if (!mounted) return;
    setState(() {
      _caricamento = false;
      _errore = messaggio;
    });
  }

  /// Apre il form di creazione partita (UI_PAR_2) dopo aver letto i campi.
  ///
  /// Se la lettura dei campi fallisce mostra il messaggio del Control e lascia
  /// riprovare: il form non si apre con una lista vuota. Al ritorno ricarica
  /// gli elenchi, perche' la partita puo' essere stata creata.
  Future<void> _apriCreazione() async {
    if (_aperturaCreazione) return;
    setState(() {
      _aperturaCreazione = true;
      _erroreCreazione = null;
    });
    try {
      final List<Campo> campi = await ref
          .read(gestioneCampiControlProvider)
          .visualizzaCampi();
      if (!mounted) return;
      setState(() => _aperturaCreazione = false);
      await context.push<Object?>(
        '/partite/nuova',
        extra: <String, Object?>{
          'gestionePartitaControl': ref.read(gestionePartitaControlProvider),
          'campi': campi,
        },
      );
      if (mounted) await _carica(conIndicatore: false);
    } on AppException catch (errore) {
      _mostraErroreCreazione(errore.message);
    } on Object {
      _mostraErroreCreazione(AppException.unexpected().message);
    }
  }

  /// Mostra l'errore di caricamento dei campi, se la schermata e' aperta.
  void _mostraErroreCreazione(String messaggio) {
    if (!mounted) return;
    setState(() {
      _aperturaCreazione = false;
      _erroreCreazione = messaggio;
    });
  }

  /// Apre il dettaglio della [partita] (UI_PAR_4) con dati appena letti.
  ///
  /// Il dettaglio mostra la partita ricevuta dalla rotta e non la rilegge:
  /// per questo la rilegge qui il Control, insieme a campo e importi. Al
  /// ritorno ricarica gli elenchi (per esempio dopo un annullamento).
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
        },
      );
      if (mounted) await _carica(conIndicatore: false);
    } on AppException catch (errore) {
      _avvisaErroreApertura(errore.message);
    } on Object {
      _avvisaErroreApertura(AppException.unexpected().message);
    }
  }

  /// Avvisa che il dettaglio non si e' aperto e rimette la card utilizzabile.
  void _avvisaErroreApertura(String messaggio) {
    if (!mounted) return;
    setState(() => _partitaInApertura = null);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(messaggio)));
  }

  @override
  /// Costruisce la sezione scelta, con "tira per aggiornare".
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => _carica(conIndicatore: false),
        child: ListView(
          key: Key(
            widget._sezione == _Sezione.home
                ? 'dashboard_home'
                : 'dashboard_partite',
          ),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: widget._sezione == _Sezione.home
              ? _contenutoHome()
              : _contenutoPartite(),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- Home

  /// Contenuto di UI_6: card del Giocatore, "Le mie partite" e "Partite
  /// aperte vicino a te".
  List<Widget> _contenutoHome() {
    final List<Widget>? stato = _statoCaricamentoOErrore();
    if (stato != null) return stato;
    final List<Partita> inProgramma = _inProgramma();
    return [
      if (_giocatore != null) ...[
        _cardGiocatore(_giocatore!),
        const SizedBox(height: 12),
      ],
      _cardSezione(
        titolo: 'LE MIE PARTITE',
        figli: inProgramma.isEmpty
            ? [
                const Center(
                  child: Text(
                    'Nessuna partita in programma',
                    style: TextStyle(
                      color: ColoriKickly.testo,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Non hai confermato la presenza in nessuna partita '
                  'in programma.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: ColoriKickly.testoSecondario),
                ),
                const SizedBox(height: 16),
                _pulsanteCreaPartita(pieno: false),
              ]
            : [
                for (final Partita p in inProgramma.take(3)) _rigaPartita(p),
                _collegamento(
                  chiave: 'dashboard_mostra_mie_partite',
                  testo: 'Mostra tutte le partite',
                  azione: () => context.go('/partite'),
                ),
              ],
      ),
      const SizedBox(height: 12),
      _cardSezione(
        titolo: 'PARTITE APERTE VICINO A TE',
        figli: _pubblicheNonMie().isEmpty
            ? [
                const Text(
                  'Nessuna partita pubblica con posti liberi al momento.',
                  style: TextStyle(color: ColoriKickly.testoSecondario),
                ),
              ]
            : [
                for (final Partita p in _pubblicheNonMie().take(3))
                  _rigaPartita(p, conUnisciti: true),
                _collegamento(
                  chiave: 'dashboard_mostra_tutte',
                  testo: 'Mostra tutte le partite',
                  azione: () => context.go('/partite'),
                ),
              ],
      ),
    ];
  }

  /// Card con nome, ruolo e piede del Giocatore, come in UI_6.
  ///
  /// Le statistiche (gol, assist, presenze, MVP) e "Vedi scheda completa"
  /// non ci sono: nessun Control le fornisce ancora (D4 le assegna al Control
  /// di RF_POS_2).
  Widget _cardGiocatore(Giocatore giocatore) {
    final String iniziali =
        '${giocatore.nome.isEmpty ? '' : giocatore.nome[0]}'
                '${giocatore.cognome.isEmpty ? '' : giocatore.cognome[0]}'
            .toUpperCase();
    final String? ruolo = giocatore.ruoloPreferitoInCampo;
    final String? piede = giocatore.piedeDominante;
    final String dettaglio = [
      ?ruolo,
      if (piede != null) 'Piede ${piede.toLowerCase()}',
    ].join(' · ');
    return Card(
      key: const Key('dashboard_card_giocatore'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: ColoriKickly.campo,
              child: Text(
                iniziali,
                style: const TextStyle(
                  color: ColoriKickly.testo,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${giocatore.nome} ${giocatore.cognome}',
                    style: const TextStyle(
                      color: ColoriKickly.testo,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (dettaglio.isNotEmpty)
                    Text(
                      dettaglio,
                      style: const TextStyle(
                        color: ColoriKickly.testoSecondario,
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

  /// Card con un'etichetta in maiuscolo e il contenuto indicato.
  Widget _cardSezione({required String titolo, required List<Widget> figli}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titolo, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 12),
            ...figli,
          ],
        ),
      ),
    );
  }

  /// Riga di una partita nelle card della Home: data, formato e, per le
  /// pubbliche, "Unisciti" che apre il dettaglio dove si risponde "Ci sono".
  Widget _rigaPartita(Partita partita, {bool conUnisciti = false}) {
    final bool inApertura = _partitaInApertura == partita.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        key: Key('dashboard_partita_${partita.id}'),
        onTap: _partitaInApertura == null ? () => _apriPartita(partita) : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _etichettaData(partita.dataOra, breve: true),
                    style: const TextStyle(
                      color: ColoriKickly.testo,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _descrizione(partita),
                    style: const TextStyle(color: ColoriKickly.testoSecondario),
                  ),
                ],
              ),
            ),
            if (inApertura)
              const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            else if (conUnisciti)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FilledButton(
                    key: Key('dashboard_unisciti_${partita.id}'),
                    onPressed: _partitaInApertura == null
                        ? () => _apriPartita(partita)
                        : null,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      shape: const StadiumBorder(),
                    ),
                    child: const Text('Unisciti'),
                  ),
                  const SizedBox(height: 8),
                  _badgeStatoPersonale(partita),
                ],
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _etichettaStato(partita.stato),
                    style: TextStyle(
                      color: _coloreStato(partita.stato),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _badgeStatoPersonale(partita),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// Collegamento testuale in accento, come "Mostra tutte le partite".
  Widget _collegamento({
    required String chiave,
    required String testo,
    required VoidCallback azione,
  }) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        key: Key(chiave),
        onPressed: azione,
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: const Size(0, 32),
          foregroundColor: ColoriKickly.accento,
        ),
        child: Text(testo),
      ),
    );
  }

  // ------------------------------------------------------------- Partite

  /// Contenuto di UI_PAR_1: "Crea partita", filtri e elenchi per sezione.
  List<Widget> _contenutoPartite() {
    final List<Widget> intestazione = [
      _pulsanteCreaPartita(pieno: true),
      const SizedBox(height: 16),
      Row(
        children: [
          _chipFiltro('In programma', _Filtro.inProgramma),
          const SizedBox(width: 8),
          _chipFiltro('Disputate', _Filtro.disputate),
        ],
      ),
      const SizedBox(height: 16),
    ];
    final List<Widget>? stato = _statoCaricamentoOErrore();
    if (stato != null) return [...intestazione, ...stato];

    if (_filtro == _Filtro.disputate) {
      final List<Partita> disputate = _disputate();
      return [
        ...intestazione,
        if (disputate.isEmpty)
          const Text(
            'Non hai ancora disputato nessuna partita.',
            style: TextStyle(color: ColoriKickly.testoSecondario),
          )
        else
          for (final Partita p in disputate) _cardPartita(p),
      ];
    }

    final DateTime limiteSettimana = DateTime.now().add(
      const Duration(days: 7),
    );
    final List<Partita> programma = _inProgramma();
    final List<Partita> settimana = programma
        .where((Partita p) => p.dataOra.isBefore(limiteSettimana))
        .toList();
    final List<Partita> dopo = programma
        .where((Partita p) => !p.dataOra.isBefore(limiteSettimana))
        .toList();
    final List<Partita> vicine = _pubblicheNonMie();
    return [
      ...intestazione,
      if (programma.isEmpty && vicine.isEmpty)
        const Text(
          'Nessuna partita in programma. Crea una partita o aspetta che '
          'ne venga pubblicata una.',
          style: TextStyle(color: ColoriKickly.testoSecondario),
        ),
      if (settimana.isNotEmpty) ...[
        _etichettaSezione('QUESTA SETTIMANA'),
        for (final Partita p in settimana) _cardPartita(p),
      ],
      if (dopo.isNotEmpty) ...[
        _etichettaSezione('PIÙ AVANTI'),
        for (final Partita p in dopo) _cardPartita(p),
      ],
      if (vicine.isNotEmpty) ...[
        _etichettaSezione('VICINO A TE'),
        for (final Partita p in vicine) _cardPartita(p, pubblica: true),
      ],
    ];
  }

  /// Chip del filtro "In programma" / "Disputate".
  Widget _chipFiltro(String testo, _Filtro filtro) {
    final bool selezionato = _filtro == filtro;
    return ChoiceChip(
      key: Key('dashboard_filtro_${filtro.name}'),
      label: Text(testo),
      selected: selezionato,
      onSelected: (_) => setState(() => _filtro = filtro),
    );
  }

  /// Etichetta in maiuscolo sopra un gruppo di partite.
  Widget _etichettaSezione(String testo) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Text(testo, style: Theme.of(context).textTheme.labelMedium),
    );
  }

  /// Card di una partita come in UI_PAR_1: data, stato e descrizione.
  Widget _cardPartita(Partita partita, {bool pubblica = false}) {
    final bool inApertura = _partitaInApertura == partita.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('dashboard_partita_${partita.id}'),
          onTap: _partitaInApertura == null
              ? () => _apriPartita(partita)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _etichettaData(partita.dataOra),
                        style: const TextStyle(
                          color: ColoriKickly.testo,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _descrizione(partita, pubblica: pubblica),
                        style: const TextStyle(
                          color: ColoriKickly.testoSecondario,
                        ),
                      ),
                    ],
                  ),
                ),
                if (inApertura)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  )
                else
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        _etichettaStato(partita.stato),
                        style: TextStyle(
                          color: _coloreStato(partita.stato),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _badgeStatoPersonale(partita),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Comuni

  /// Pulsante "Crea partita": pieno nella sezione "Partite" (UI_PAR_1),
  /// con bordo nello stato vuoto della Home (UI_6). Mostra l'eventuale errore
  /// del caricamento dei campi.
  Widget _pulsanteCreaPartita({required bool pieno}) {
    final Widget contenuto = _aperturaCreazione
        ? const SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          )
        : const Text('Crea partita');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pieno)
          FilledButton(
            key: const Key('dashboard_crea_partita'),
            onPressed: _aperturaCreazione ? null : _apriCreazione,
            child: contenuto,
          )
        else
          OutlinedButton(
            key: const Key('dashboard_crea_partita'),
            onPressed: _aperturaCreazione ? null : _apriCreazione,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: const StadiumBorder(),
              side: const BorderSide(color: ColoriKickly.bordo),
              foregroundColor: ColoriKickly.testo,
            ),
            child: contenuto,
          ),
        if (_erroreCreazione != null) ...[
          const SizedBox(height: 8),
          Text(
            _erroreCreazione!,
            key: const Key('dashboard_errore_creazione'),
            style: const TextStyle(color: ColoriKickly.errore),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: _aperturaCreazione ? null : _apriCreazione,
              child: const Text('Riprova'),
            ),
          ),
        ],
      ],
    );
  }

  /// Widget di caricamento o di errore al posto degli elenchi; null quando
  /// gli elenchi sono disponibili.
  List<Widget>? _statoCaricamentoOErrore() {
    if (_caricamento && _miePartite == null) {
      return const [
        SegnapostoCaricamento(margine: EdgeInsets.symmetric(vertical: 8)),
      ];
    }
    if (_errore != null && _miePartite == null) {
      return [
        Text(
          _errore!,
          key: const Key('dashboard_errore'),
          style: const TextStyle(color: ColoriKickly.errore),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(onPressed: _carica, child: const Text('Riprova')),
        ),
      ];
    }
    return null;
  }

  /// Partite del Giocatore da giocare: Aperta, Completa o Confermata (le
  /// Annullata non compaiono, come nella dashboard della lega).
  List<Partita> _inProgramma() {
    const Set<String> stati = {
      StatoPartita.aperta,
      StatoPartita.completa,
      StatoPartita.confermata,
    };
    final DateTime adesso = DateTime.now();
    return (_miePartite ?? const <Partita>[])
        .where(
          (Partita p) => stati.contains(p.stato) && _ancoraDaGiocare(p, adesso),
        )
        .toList();
  }

  /// Dice se la partita si puo' ancora giocare e quindi resta "in programma".
  ///
  /// Una partita Aperta o Completa con l'orario d'inizio gia' passato non si
  /// giochera' piu' (lo slot non e' confermato), ma nessuno la chiude: senza
  /// questo filtro resterebbe in elenco per sempre. Una Confermata resta
  /// visibile finche' non passa a Conclusa (D1), anche mentre si gioca. Lo
  /// stesso criterio vale per le etichette dello stato personale, cosi' ogni
  /// card mostrata ha la sua.
  static bool _ancoraDaGiocare(Partita partita, DateTime adesso) {
    return partita.stato == StatoPartita.confermata ||
        partita.dataOra.isAfter(adesso);
  }

  /// Partite del Giocatore gia' giocate (Conclusa), dalla piu' recente.
  List<Partita> _disputate() {
    return (_miePartite ?? const <Partita>[])
        .where((Partita p) => p.stato == StatoPartita.conclusa)
        .toList()
      ..sort((Partita a, Partita b) => b.dataOra.compareTo(a.dataOra));
  }

  /// Partite pubbliche che il Giocatore non ha gia' tra le sue.
  List<Partita> _pubblicheNonMie() {
    final Set<String> mie = {
      for (final Partita p in _miePartite ?? const <Partita>[]) p.id,
    };
    return (_pubbliche ?? const <Partita>[])
        .where((Partita p) => !mie.contains(p.id))
        .toList();
  }

  /// Seconda riga di una partita: formato, numero di giocatori e ruolo.
  String _descrizione(Partita partita, {bool pubblica = false}) {
    final String formato = partita.tipologia.contains('vs')
        ? partita.tipologia
        : partita.tipologia.replaceFirst('v', 'vs');
    return [
      'Calcetto $formato',
      '${partita.numPartecipantiRichiesti} giocatori',
      if (partita.giocatoreId == _idGiocatore)
        'organizzi tu'
      else if (pubblica)
        'partita pubblica',
    ].join(' · ');
  }

  /// Etichetta di stato in maiuscolo, come "COMPLETA" in UI_PAR_1.
  String _etichettaStato(String stato) => stato.toUpperCase();

  /// Mostra l'etichetta personale già calcolata per la partita.
  Widget _badgeStatoPersonale(Partita partita) {
    final _StatoPersonalePartita? stato = _statiPersonali[partita.id];
    if (stato == null) {
      throw StateError('Stato personale non caricato per ${partita.id}.');
    }

    final ColorScheme colori = Theme.of(context).colorScheme;
    return Container(
      key: Key('dashboard_stato_personale_${partita.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: colori.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        stato.etichetta,
        style: TextStyle(
          color: colori.onSecondaryContainer,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  /// Colore dell'etichetta di stato: accento per Completa e Confermata.
  Color _coloreStato(String stato) {
    return stato == StatoPartita.completa || stato == StatoPartita.confermata
        ? ColoriKickly.accento
        : ColoriKickly.testoSecondario;
  }

  /// Data e ora in italiano: "Giovedì 29 · 21:00"; con [breve] "Oggi 21:00"
  /// e "Domani 20:30" per oggi e domani, come in UI_6.
  String _etichettaData(DateTime dataOra, {bool breve = false}) {
    const List<String> giorni = [
      'Lunedì',
      'Martedì',
      'Mercoledì',
      'Giovedì',
      'Venerdì',
      'Sabato',
      'Domenica',
    ];
    final DateTime locale = dataOra.toLocal();
    final DateTime oggi = DateTime.now();
    final DateTime inizioOggi = DateTime(oggi.year, oggi.month, oggi.day);
    final DateTime giorno = DateTime(locale.year, locale.month, locale.day);
    final int differenza = giorno.difference(inizioOggi).inDays;
    final String ora =
        '${locale.hour.toString().padLeft(2, '0')}:'
        '${locale.minute.toString().padLeft(2, '0')}';
    if (breve && differenza == 0) return 'Oggi $ora';
    if (breve && differenza == 1) return 'Domani $ora';
    return '${giorni[locale.weekday - 1]} ${locale.day} · $ora';
  }
}
