// Boundary FormVotoMVP della tabella degli oggetti del RAD:
// mostra la votazione e permette di esprimere il voto (UC_MVP_1, RF_POS_1).
//
// Ordine delle chiamate, in assenza di un sequence diagram:
// FormVotoMVP -> VotoMVPControl.caricaGiocatoriVotabili() ->
// VotoMVPControl.votaMVP(). La Boundary chiama solo il Control e non importa
// SDK esterni (DG9).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/provider/voto_mvp_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../partite/domain/partecipazione.dart';

/// Mostra la votazione MVP di una partita e consente di inviare una preferenza.
class FormVotoMVP extends ConsumerStatefulWidget {
  /// Crea il modulo per la partita identificata da [partitaId].
  const FormVotoMVP({super.key, required this.partitaId});

  /// Identificativo tecnico ricevuto dalla rotta `/partite/:id/voto-mvp`.
  final String partitaId;

  @override
  /// Crea lo stato che conserva partecipanti, selezione ed esito del voto.
  ConsumerState<FormVotoMVP> createState() => _FormVotoMVPState();
}

/// Gestisce caricamento, selezione, invio e messaggi della votazione.
class _FormVotoMVPState extends ConsumerState<FormVotoMVP> {
  List<Partecipazione> _giocatoriVotabili = const [];
  String? _giocatoreSelezionatoId;
  String? _errore;
  bool _caricamento = true;
  bool _mostraSelezione = false;
  bool _votoRegistrato = false;

  @override
  /// Carica i partecipanti quando la schermata viene aperta.
  void initState() {
    super.initState();
    unawaited(_caricaGiocatoriVotabili());
  }

  /// Recupera dal Control i partecipanti votabili per l'utente autenticato.
  ///
  /// Gli errori applicativi sono mostrati senza esporre dettagli tecnici e
  /// impediscono di proporre il comando di voto.
  Future<void> _caricaGiocatoriVotabili() async {
    final String? votanteId = ref.read(idGiocatoreAutenticatoProvider)();
    if (votanteId == null) {
      _mostraErrore('Sessione scaduta: accedi di nuovo');
      return;
    }

    try {
      final giocatori = await ref
          .read(votoMVPControlProvider)
          .caricaGiocatoriVotabili(widget.partitaId, votanteId);
      if (!mounted) return;
      setState(() {
        _giocatoriVotabili = giocatori;
        _caricamento = false;
        _errore = null;
      });
    } on AppException catch (errore) {
      _mostraErrore(errore.message);
    }
  }

  /// Invia al Control il giocatore selezionato e mostra l'esito della richiesta.
  ///
  /// Anche la selezione mancante viene inviata al Control, che restituisce il
  /// messaggio applicativo previsto per questa condizione.
  Future<void> _confermaVoto() async {
    final String? votanteId = ref.read(idGiocatoreAutenticatoProvider)();
    if (votanteId == null) {
      _mostraErrore('Sessione scaduta: accedi di nuovo');
      return;
    }

    setState(() {
      _caricamento = true;
      _errore = null;
    });
    try {
      await ref
          .read(votoMVPControlProvider)
          .votaMVP(widget.partitaId, votanteId, _giocatoreSelezionatoId);
      if (!mounted) return;
      setState(() {
        _caricamento = false;
        _votoRegistrato = true;
      });
    } on AppException catch (errore) {
      _mostraErrore(errore.message);
    }
  }

  /// Aggiorna il messaggio d'errore se la schermata è ancora attiva.
  void _mostraErrore(String messaggio) {
    if (!mounted) return;
    setState(() {
      _caricamento = false;
      _errore = messaggio;
    });
  }

  /// Apre la selezione dopo che il Control ha confermato i votabili.
  void _apriSelezione() {
    setState(() {
      _mostraSelezione = true;
      _errore = null;
    });
  }

  /// Seleziona un partecipante senza mostrare il suo identificativo tecnico.
  void _selezionaGiocatore(String giocatoreId) {
    setState(() {
      _giocatoreSelezionatoId = giocatoreId;
      _errore = null;
    });
  }

  /// Mostra un errore temporaneo del caricamento e permette di riprovare.
  Future<void> _riprovaCaricamento() async {
    setState(() {
      _caricamento = true;
      _errore = null;
    });
    await _caricaGiocatoriVotabili();
  }

  @override
  /// Costruisce la schermata coerente con lo stato corrente della votazione.
  Widget build(BuildContext context) {
    return Theme(
      data: TemaKickly.crea(),
      child: Builder(
        builder: (BuildContext context) {
          final bool schermataVoto = _mostraSelezione && !_votoRegistrato;
          final String titolo = _votoRegistrato
              ? 'Voto registrato'
              : schermataVoto
              ? 'Vota l\'MVP'
              : 'Partita terminata';
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Indietro',
                icon: Icon(
                  _votoRegistrato || schermataVoto
                      ? Icons.close
                      : Icons.arrow_back,
                ),
                onPressed: _caricamento
                    ? null
                    : () => Navigator.of(context).maybePop(),
              ),
              title: Text(titolo),
            ),
            body: SafeArea(
              child: _caricamento
                  ? const Center(child: CircularProgressIndicator())
                  : _votoRegistrato
                  ? _contenutoSuccesso(context)
                  : schermataVoto
                  ? _contenutoSelezione(context)
                  : _contenutoVotazione(context),
            ),
            bottomNavigationBar: _barraAzione(schermataVoto),
          );
        },
      ),
    );
  }

  /// Mostra l'invito a votare oppure l'errore restituito durante il caricamento.
  Widget _contenutoVotazione(BuildContext context) {
    final TextTheme testo = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('VOTAZIONE MVP', style: testo.labelMedium),
                const SizedBox(height: 12),
                Text(
                  'Scegli il migliore in campo. Ogni partecipante esprime '
                  'un voto e non può votare sé stesso.',
                  style: testo.bodyLarge,
                ),
              ],
            ),
          ),
        ),
        if (_errore != null) ...[
          const SizedBox(height: 16),
          _messaggioErrore(_errore!),
        ],
        if (_errore == null && _giocatoriVotabili.isEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Non ci sono altri giocatori disponibili per il voto.',
            style: testo.bodyLarge,
          ),
        ],
      ],
    );
  }

  /// Mostra i partecipanti votabili e l'eventuale errore della conferma.
  Widget _contenutoSelezione(BuildContext context) {
    final TextTheme testo = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Un solo voto a partita. Il tuo nome non compare tra i votanti.',
          style: testo.bodyLarge,
        ),
        const SizedBox(height: 20),
        Text('CONVOCATI DELLA PARTITA', style: testo.labelMedium),
        const SizedBox(height: 8),
        for (int indice = 0; indice < _giocatoriVotabili.length; indice++)
          _schedaGiocatore(context, _giocatoriVotabili[indice], indice),
        if (_errore != null) ...[
          const SizedBox(height: 12),
          _messaggioErrore(_errore!),
        ],
      ],
    );
  }

  /// Crea una riga selezionabile mostrando solo le statistiche disponibili.
  Widget _schedaGiocatore(
    BuildContext context,
    Partecipazione partecipazione,
    int indice,
  ) {
    final bool selezionato =
        _giocatoreSelezionatoId == partecipazione.giocatoreId;
    return Semantics(
      button: true,
      selected: selezionato,
      label:
          'Partecipante ${indice + 1}, ${partecipazione.golPartita} gol, '
          '${partecipazione.assistPartita} assist',
      child: Card(
        child: InkWell(
          key: ValueKey<String>('form_voto_mvp_giocatore_${partecipazione.id}'),
          borderRadius: BorderRadius.circular(16),
          onTap: _caricamento
              ? null
              : () => _selezionaGiocatore(partecipazione.giocatoreId),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: selezionato
                  ? Border.all(color: ColoriKickly.accento)
                  : null,
            ),
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(
                  selezionato
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selezionato
                      ? ColoriKickly.accento
                      : ColoriKickly.testoSecondario,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giocatore',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${partecipazione.golPartita} gol · '
                        '${partecipazione.assistPartita} assist',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Conferma l'avvenuta registrazione senza inventare dati del votato.
  Widget _contenutoSuccesso(BuildContext context) {
    final TextTheme testo = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 64),
        Icon(
          Icons.check_circle,
          size: 72,
          color: ColoriKickly.accento.withValues(alpha: 0.75),
        ),
        const SizedBox(height: 24),
        Text(
          'Voto registrato',
          textAlign: TextAlign.center,
          style: testo.headlineSmall?.copyWith(
            color: ColoriKickly.testo,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'La tua preferenza è stata salvata. Il risultato sarà pubblicato '
          'alla chiusura della votazione.',
          textAlign: TextAlign.center,
          style: testo.bodyLarge,
        ),
        const SizedBox(height: 32),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Il voto è anonimo e non può essere modificato dopo la conferma.',
              style: testo.bodyLarge,
            ),
          ),
        ),
      ],
    );
  }

  /// Presenta l'errore applicativo senza esporre dettagli tecnici.
  Widget _messaggioErrore(String messaggio) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          messaggio,
          key: const ValueKey<String>('form_voto_mvp_errore'),
          style: const TextStyle(color: ColoriKickly.errore),
        ),
      ),
    );
  }

  /// Costruisce l'azione principale coerente con caricamento ed esito.
  Widget? _barraAzione(bool schermataVoto) {
    if (_caricamento) return null;

    if (_votoRegistrato) {
      return SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: OutlinedButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Torna alla partita'),
        ),
      );
    }

    if (schermataVoto) {
      return SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton(
          key: const ValueKey<String>('form_voto_mvp_conferma'),
          onPressed: _confermaVoto,
          child: const Text('Conferma voto'),
        ),
      );
    }

    if (_errore != null) {
      return SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: FilledButton(
          onPressed: _riprovaCaricamento,
          child: const Text('Riprova'),
        ),
      );
    }

    if (_giocatoriVotabili.isEmpty) return null;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: FilledButton(
        key: const ValueKey<String>('form_voto_mvp_apri'),
        onPressed: _apriSelezione,
        child: const Text('Vota l\'MVP'),
      ),
    );
  }
}
