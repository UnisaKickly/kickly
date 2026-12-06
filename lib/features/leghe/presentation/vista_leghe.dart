// Boundary VistaLeghe della tabella degli oggetti del RAD (§3.4.4.1.2):
// sezione "Leghe" con l'elenco delle leghe a cui il Giocatore e' iscritto
// (UI_LEG_1) e l'ingresso a "Crea lega" (UC_LEG_1 passo 1).
//
// Ordine delle chiamate: VistaLeghe -> GestioneLegaControl.visualizzaLeghe()
// -> LegaRepository.findByGiocatore() / isAmministratore(). Chiama solo il
// Control (DG9). "Unisciti" apre FormAdesioneLega (KCK-312).
//
// Ricerca delle leghe pubbliche (UC_LEG_1 A1, KCK-372): "Cerca leghe
// pubbliche", sotto i pulsanti Crea lega e Unisciti, mostra in questa stessa
// sezione il campo di ricerca e l'elenco.
// Ordine delle chiamate: VistaLeghe ->
// GestioneAdesioneControl.cercaLeghePubbliche() ->
// LegaRepository.findPubbliche(); toccando una lega: VistaLeghe ->
// GestioneAdesioneControl.accediDirettamente() -> LegaRepository.findById() /
// findByGiocatore() / aggiungiMembro(). I membri, la prossima gara e le
// convocazioni di UI_LEG_1 non sono ancora disponibili (RF_LEG_4 e partite).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../domain/gestione_adesione_control.dart';
import '../domain/lega.dart';

/// Sezione "Leghe" con le leghe del Giocatore (UI_LEG_1).
class VistaLeghe extends ConsumerStatefulWidget {
  /// Crea la sezione "Leghe".
  const VistaLeghe({super.key});

  @override
  /// Crea lo stato che conserva elenco, caricamento ed errore.
  ConsumerState<VistaLeghe> createState() => _VistaLegheState();
}

/// Stato di VistaLeghe: elenco caricato dal Control, caricamento ed errore.
class _VistaLegheState extends ConsumerState<VistaLeghe> {
  /// Leghe del Giocatore con il suo ruolo; null finche' non sono caricate.
  List<({Lega lega, bool amministratore})>? _leghe;

  /// True mentre la richiesta al Control e' in corso.
  bool _caricamento = true;

  /// Messaggio dell'ultimo errore di caricamento, null se non ce n'e'.
  String? _errore;

  /// True quando la sezione mostra la ricerca delle leghe pubbliche (A1) al
  /// posto delle proprie leghe.
  bool _ricercaAperta = false;

  /// Leghe pubbliche trovate; null finche' la ricerca non ha risposto.
  List<Lega>? _pubbliche;

  /// True mentre la ricerca delle leghe pubbliche e' in corso.
  bool _caricamentoPubbliche = false;

  /// Messaggio dell'ultimo errore della ricerca, null se non ce n'e'.
  String? _errorePubbliche;

  /// Testo digitato nel campo di ricerca per nome.
  final TextEditingController _testoRicerca = TextEditingController();

  /// Numero dell'ultima ricerca avviata: una risposta piu' vecchia, arrivata
  /// dopo una piu' recente, non deve sovrascrivere l'elenco.
  int _numeroRicerca = 0;

  @override
  /// Carica l'elenco appena la schermata si apre.
  void initState() {
    super.initState();
    _caricaLeghe();
  }

  @override
  /// Libera il controller del campo di ricerca.
  void dispose() {
    _testoRicerca.dispose();
    super.dispose();
  }

  /// Chiede al Control le leghe del Giocatore e aggiorna la schermata.
  ///
  /// In caso di errore (es. rete) mostra il messaggio dell'eccezione e il
  /// pulsante "Riprova", che richiama questo metodo.
  Future<void> _caricaLeghe() async {
    setState(() {
      _caricamento = true;
      _errore = null;
    });
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    try {
      if (idGiocatore == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      final List<({Lega lega, bool amministratore})> leghe = await ref
          .read(gestioneLegaControlProvider)
          .visualizzaLeghe(idGiocatore);
      if (!mounted) return;
      setState(() {
        _leghe = leghe;
        _caricamento = false;
      });
    } on AppException catch (errore) {
      _mostraErrore(errore.message);
    } on Object {
      _mostraErrore('Si e\' verificato un errore. Riprova.');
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

  /// Apre FormLega in creazione (UC_LEG_1 passo 1, "Crea Nuova Lega").
  void _apriCreazione() => context.push('/leghe/nuova');

  /// Apre FormAdesioneLega per unirsi a una lega con un codice d'invito
  /// (UC_LEG_1 passo 6).
  void _apriAdesione() => context.push('/leghe/unisciti');

  /// Apre la dashboard della lega selezionata (DashboardLega, KCK-216).
  void _apriLega(Lega lega) => context.push('/leghe/${lega.id}', extra: lega);

  /// Passa alla ricerca delle leghe pubbliche e carica subito l'elenco
  /// (UC_LEG_1 A1).
  void _apriRicerca() {
    _testoRicerca.clear();
    setState(() {
      _ricercaAperta = true;
      _pubbliche = null;
    });
    _cercaPubbliche();
  }

  /// Torna all'elenco delle proprie leghe.
  void _chiudiRicerca() => setState(() => _ricercaAperta = false);

  /// Chiede al Control le leghe pubbliche con il nome digitato.
  ///
  /// Se nel frattempo parte un'altra ricerca, la risposta vecchia si scarta.
  Future<void> _cercaPubbliche() async {
    final int numero = ++_numeroRicerca;
    setState(() {
      _caricamentoPubbliche = true;
      _errorePubbliche = null;
    });
    try {
      final List<Lega> trovate = await ref
          .read(gestioneAdesioneControlProvider)
          .cercaLeghePubbliche(testo: _testoRicerca.text);
      if (!mounted || numero != _numeroRicerca) return;
      setState(() {
        _pubbliche = trovate;
        _caricamentoPubbliche = false;
      });
    } on AppException catch (errore) {
      _mostraErrorePubbliche(numero, errore.message);
    } on Object {
      _mostraErrorePubbliche(numero, 'Si e\' verificato un errore. Riprova.');
    }
  }

  /// Mostra l'errore della ricerca, se e' ancora quella piu' recente.
  void _mostraErrorePubbliche(int numero, String messaggio) {
    if (!mounted || numero != _numeroRicerca) return;
    setState(() {
      _caricamentoPubbliche = false;
      _errorePubbliche = messaggio;
    });
  }

  /// Entra in una lega pubblica trovata, senza codice d'invito (A1), e ne
  /// apre la dashboard.
  ///
  /// Chi e' gia' membro non viene iscritto di nuovo: gli si apre solo la
  /// dashboard. Per ogni altro errore resta nella ricerca con un avviso.
  Future<void> _entraInLega(Lega lega) async {
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    bool nuovoMembro = false;
    try {
      if (idGiocatore == null) {
        throw AppException(
          message: 'Sessione scaduta: accedi di nuovo',
          code: 'sessione_assente',
        );
      }
      await ref
          .read(gestioneAdesioneControlProvider)
          .accediDirettamente(idLega: lega.id, idGiocatore: idGiocatore);
      nuovoMembro = true;
    } on GiocatoreGiaMembroException {
      // Gia' membro: nessuna nuova adesione, si apre solo la dashboard.
    } on AppException catch (errore) {
      _mostraAvviso(errore.message);
      return;
    } on Object {
      _mostraAvviso('Si e\' verificato un errore. Riprova.');
      return;
    }
    if (!mounted) return;
    // La lega appena aderita deve comparire tra le proprie leghe al ritorno.
    if (nuovoMembro) unawaited(_caricaLeghe());
    _apriLega(lega);
  }

  /// Mostra un breve avviso in fondo alla schermata, se e' aperta.
  void _mostraAvviso(String messaggio) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(messaggio)));
  }

  @override
  /// Costruisce la sezione con lo stile dei mock-up del RAD.
  Widget build(BuildContext context) {
    return Theme(
      data: TemaKickly.crea(),
      child: Builder(
        builder: (BuildContext context) {
          final TextTheme testo = Theme.of(context).textTheme;
          // Con la ricerca aperta il tasto indietro la chiude e non esce
          // dalla sezione.
          return PopScope(
            canPop: !_ricercaAperta,
            onPopInvokedWithResult: (bool esci, Object? risultato) {
              if (!esci) _chiudiRicerca();
            },
            child: Scaffold(
              appBar: AppBar(
                title: Text(_ricercaAperta ? 'Leghe pubbliche' : 'Leghe'),
                leading: _ricercaAperta
                    ? IconButton(
                        key: const Key('vista_leghe_chiudi_ricerca'),
                        icon: const Icon(Icons.arrow_back),
                        tooltip: 'Torna alle tue leghe',
                        onPressed: _chiudiRicerca,
                      )
                    : null,
              ),
              body: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: _ricercaAperta
                      ? _contenutoRicerca(testo)
                      : _contenutoElenco(testo),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Corpo della sezione con le proprie leghe: "Crea lega", "Unisciti",
  /// elenco e ingresso alla ricerca delle leghe pubbliche.
  List<Widget> _contenutoElenco(TextTheme testo) {
    return [
      Row(
        children: [
          Expanded(
            child: FilledButton(
              key: const Key('vista_leghe_crea'),
              onPressed: _apriCreazione,
              child: const Text('Crea lega'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            // Apre FormAdesioneLega (KCK-312, RNF_U_2: prima
            // delle 3 interazioni per unirsi a una lega).
            child: OutlinedButton(
              key: const Key('vista_leghe_unisciti'),
              onPressed: _apriAdesione,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: const StadiumBorder(),
                side: const BorderSide(color: ColoriKickly.bordo),
                foregroundColor: ColoriKickly.testo,
              ),
              child: const Text('Unisciti'),
            ),
          ),
        ],
      ),
      // UC_LEG_1 A1: ricerca globale delle leghe pubbliche, a cui si accede
      // senza codice d'invito. Sta sotto i pulsanti e non in fondo all'elenco
      // (come nel mock-up UI_LEG_1): con molte leghe il link finirebbe fuori
      // schermo e la lista, costruita a richiesta, non lo avrebbe in pagina.
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          key: const Key('vista_leghe_cerca_pubbliche'),
          onPressed: _apriRicerca,
          child: const Text('Cerca leghe pubbliche'),
        ),
      ),
      const SizedBox(height: 12),
      Text('PARTECIPAZIONI ATTIVE', style: testo.labelMedium),
      const SizedBox(height: 12),
      ..._contenuto(testo),
    ];
  }

  /// Corpo della ricerca delle leghe pubbliche: campo per nome ed elenco.
  List<Widget> _contenutoRicerca(TextTheme testo) {
    return [
      TextField(
        key: const Key('vista_leghe_ricerca_testo'),
        controller: _testoRicerca,
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(
          hintText: 'Cerca per nome',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (_) => _cercaPubbliche(),
      ),
      const SizedBox(height: 16),
      ..._elencoPubbliche(testo),
    ];
  }

  /// Elenco delle leghe pubbliche: caricamento, errore, nessun risultato o
  /// le leghe trovate.
  List<Widget> _elencoPubbliche(TextTheme testo) {
    if (_caricamentoPubbliche && _pubbliche == null) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_errorePubbliche != null) {
      return [
        Text(
          _errorePubbliche!,
          key: const Key('vista_leghe_ricerca_errore'),
          style: const TextStyle(color: ColoriKickly.errore),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _cercaPubbliche,
            child: const Text('Riprova'),
          ),
        ),
      ];
    }
    final List<Lega> trovate = _pubbliche ?? const [];
    if (trovate.isEmpty) {
      return [
        Text(
          'Nessuna lega pubblica trovata.',
          key: const Key('vista_leghe_ricerca_vuota'),
          style: testo.bodyLarge,
        ),
      ];
    }
    return [
      for (final Lega lega in trovate)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _cardLegaPubblica(lega),
        ),
    ];
  }

  /// Card di una lega pubblica trovata: nome e formato. Toccarla entra nella
  /// lega senza codice d'invito.
  Widget _cardLegaPubblica(Lega lega) {
    final String perSquadra = lega.tipologiaMatch.split('v').first;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('vista_leghe_pubblica_${lega.id}'),
        onTap: () => _entraInLega(lega),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lega.nome,
                style: const TextStyle(
                  color: ColoriKickly.testo,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Calcio a $perSquadra · Pubblica',
                style: const TextStyle(color: ColoriKickly.testoSecondario),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Contenuto sotto il titolo: caricamento, errore, lista vuota o leghe.
  List<Widget> _contenuto(TextTheme testo) {
    if (_caricamento) {
      return const [
        Padding(
          padding: EdgeInsets.all(32),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_errore != null) {
      return [
        Text(
          _errore!,
          key: const Key('vista_leghe_errore'),
          style: const TextStyle(color: ColoriKickly.errore),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _caricaLeghe,
            child: const Text('Riprova'),
          ),
        ),
      ];
    }
    final List<({Lega lega, bool amministratore})> leghe = _leghe ?? const [];
    if (leghe.isEmpty) {
      return [
        Text(
          'Non sei ancora iscritto a nessuna lega. Creane una o unisciti '
          'con un codice d\'invito.',
          style: testo.bodyLarge,
        ),
      ];
    }
    return [
      for (final voce in leghe)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _cardLega(voce.lega, voce.amministratore),
        ),
    ];
  }

  /// Card di una lega come in UI_LEG_1: nome, badge del ruolo, formato e
  /// privacy.
  Widget _cardLega(Lega lega, bool amministratore) {
    final String privacy = lega.privacy == PrivacyLega.privata
        ? 'Privata'
        : 'Pubblica';
    final String perSquadra = lega.tipologiaMatch.split('v').first;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('vista_leghe_lega_${lega.id}'),
        onTap: () => _apriLega(lega),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      lega.nome,
                      style: const TextStyle(
                        color: ColoriKickly.testo,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    amministratore ? 'ADMIN' : 'MEMBRO',
                    style: const TextStyle(
                      color: ColoriKickly.testoSecondario,
                      fontSize: 12,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Calcio a $perSquadra · $privacy',
                style: const TextStyle(color: ColoriKickly.testoSecondario),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
