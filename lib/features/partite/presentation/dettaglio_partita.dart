import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../strutture/domain/campo.dart';
import '../domain/gestione_partita_control.dart';
import '../domain/partita.dart';
import '../domain/prenotazione_control.dart';

/// Boundary del riepilogo della nuova partita prima della pubblicazione
/// (UI_PAR_3, UC_PAR_1 passi 3-5).
class DettaglioPartita extends StatefulWidget {
  /// Crea il riepilogo con gli stessi dati e il risultato del Control
  /// trasferiti da FormCreazionePartita.
  const DettaglioPartita({
    required this.gestionePartitaControl,
    required this.dataOra,
    required this.campo,
    required this.tipologia,
    required this.numPartecipantiRichiesti,
    required this.privacy,
    required this.giocatoreId,
    required this.tariffaOraria,
    required this.quotaIndividuale,
    this.legaId,
    this.nomeLega,
    super.key,
  });

  /// Control che finalizza atomicamente la Partita e la Prenotazione.
  final GestionePartitaControl gestionePartitaControl;

  /// Data e ora selezionate nel form.
  final DateTime dataOra;

  /// Campo scelto per la partita.
  final Campo campo;

  /// Tipologia nel formato leggibile del form, per esempio "5vs5".
  final String tipologia;

  /// Numero di partecipanti richiesti, incluso l'organizzatore.
  final int numPartecipantiRichiesti;

  /// Privacy selezionata, uno dei valori di [PrivacyPartita].
  final String privacy;

  /// Giocatore autenticato che organizza la partita.
  final String giocatoreId;

  /// Tariffa oraria restituita da `richiediRiepilogo`.
  final double tariffaOraria;

  /// Quota individuale calcolata da `GestionePartitaControl`.
  final double quotaIndividuale;

  /// Identificativo della Lega preselezionata, se presente.
  final String? legaId;

  /// Nome della Lega preselezionata, se presente.
  final String? nomeLega;

  @override
  /// Crea lo stato che gestisce pubblicazione, retry e conferma.
  State<DettaglioPartita> createState() => _DettaglioPartitaState();
}

/// Stato del riepilogo: invio in corso, errori e Partita salvata.
class _DettaglioPartitaState extends State<DettaglioPartita> {
  bool _caricamento = false;
  String? _errore;
  Partita? _partitaCreata;

  /// Finalizza la Partita tramite il Control e impedisce invii duplicati.
  ///
  /// In caso di errore mantiene il riepilogo e i suoi dati, così l'utente può
  /// riprovare o tornare al form. Dopo il successo mostra la conferma prevista
  /// dal caso d'uso senza ripetere la creazione.
  Future<void> _pubblicaPartita() async {
    if (_caricamento || _partitaCreata != null) return;

    setState(() {
      _caricamento = true;
      _errore = null;
    });

    try {
      final risultato = await widget.gestionePartitaControl.finalizzaCreazione(
        dataOra: widget.dataOra,
        campoId: widget.campo.id,
        tipologia: widget.tipologia,
        numPartecipantiRichiesti: widget.numPartecipantiRichiesti,
        privacy: widget.privacy,
        legaId: widget.legaId,
        giocatoreId: widget.giocatoreId,
      );
      if (!mounted) return;
      setState(() {
        _partitaCreata = risultato.partita;
        _caricamento = false;
      });
    } on CreazionePartitaNonRiuscitaException catch (errore) {
      _mostraErrore(errore.message);
    } on SlotNonDisponibileException catch (errore) {
      _mostraErrore(errore.message);
    } on ParametriPartitaNonValidiException catch (errore) {
      _mostraErrore(errore.message);
    } on AppException catch (errore) {
      _mostraErrore(errore.message);
    } finally {
      if (mounted && _caricamento) {
        setState(() => _caricamento = false);
      }
    }
  }

  /// Mostra l'errore del Control lasciando invariati i dati del riepilogo.
  void _mostraErrore(String messaggio) {
    if (!mounted) return;
    setState(() {
      _caricamento = false;
      _errore = messaggio;
    });
  }

  /// Torna al form precedente senza ricrearlo, conservandone lo stato.
  void _modificaDati() {
    if (context.canPop()) {
      context.pop();
    }
  }

  /// Formattta data e ora in italiano senza introdurre dipendenze.
  String _formattaDataOra(DateTime dataOra) {
    const List<String> giorni = [
      'Lunedì',
      'Martedì',
      'Mercoledì',
      'Giovedì',
      'Venerdì',
      'Sabato',
      'Domenica',
    ];
    const List<String> mesi = [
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
    final String ora = dataOra.hour.toString().padLeft(2, '0');
    final String minuti = dataOra.minute.toString().padLeft(2, '0');
    return '${giorni[dataOra.weekday - 1]} ${dataOra.day} '
        '${mesi[dataOra.month - 1]} · $ora:$minuti';
  }

  /// Rende leggibile la tipologia nel formato mostrato da UI_PAR_3.
  String _formattaTipologia(String tipologia) {
    return tipologia.replaceFirst('vs', ' vs ');
  }

  /// Formattta gli importi restituiti dal Control in notazione italiana.
  String _formattaEuro(double importo) {
    return '€ ${importo.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  /// Costruisce i dati di riepilogo e le azioni prima della pubblicazione.
  @override
  Widget build(BuildContext context) {
    final bool partitaPubblica = widget.privacy == PrivacyPartita.pubblica;
    final String visibilita = partitaPubblica
        ? 'Pubblica'
        : widget.legaId == null
        ? 'Privata'
        : 'Privata · solo membri della lega';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Indietro',
          onPressed: _modificaDati,
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Riepilogo partita'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Controlla i dati prima di pubblicare la partita. '
                'Dopo la creazione potrai modificarli fino alla conferma '
                'delle quote.',
                style: TextStyle(
                  color: ColoriKickly.testoSecondario,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _rigaDettaglio(
                        'Data e ora',
                        _formattaDataOra(widget.dataOra),
                      ),
                      _rigaDettaglio(
                        'Campo',
                        '${widget.campo.nome} · ${widget.campo.ubicazione}',
                      ),
                      _rigaDettaglio(
                        'Formato',
                        'Calcetto ${_formattaTipologia(widget.tipologia)} · '
                            '${widget.numPartecipantiRichiesti} giocatori',
                      ),
                      if (widget.legaId != null)
                        _rigaDettaglio(
                          'Lega',
                          widget.nomeLega ?? widget.legaId!,
                        ),
                      _rigaDettaglio('Visibilità', visibilita, ultimo: true),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'QUOTA PER GIOCATORE',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 12),
                      _rigaCosto(
                        'Tariffa del campo',
                        _formattaEuro(widget.tariffaOraria),
                      ),
                      _rigaCosto(
                        'Divisa per',
                        '${widget.numPartecipantiRichiesti} giocatori',
                      ),
                      const Divider(height: 24, color: ColoriKickly.bordo),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Quota calcolata',
                            style: TextStyle(
                              color: ColoriKickly.testo,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            _formattaEuro(widget.quotaIndividuale),
                            style: const TextStyle(
                              color: ColoriKickly.accento,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'La quota individuale è calcolata sulla tariffa '
                        'del campo e sul numero di partecipanti richiesti.',
                        style: TextStyle(color: ColoriKickly.testoSecondario),
                      ),
                    ],
                  ),
                ),
              ),
              if (_errore != null) _messaggioErrore(),
              if (_partitaCreata != null) _messaggioConferma(),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FilledButton(
                onPressed: _caricamento || _partitaCreata != null
                    ? null
                    : _pubblicaPartita,
                child: _caricamento
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      )
                    : Text(_errore == null ? 'Pubblica la partita' : 'Riprova'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _caricamento ? null : _modificaDati,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: ColoriKickly.testo,
                  side: const BorderSide(color: ColoriKickly.bordo),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700),
                ),
                child: const Text('Modifica i dati'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Costruisce una riga di dettaglio separata dalle altre nel mock-up.
  Widget _rigaDettaglio(
    String etichetta,
    String valore, {
    bool ultimo = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: ultimo
            ? null
            : const Border(bottom: BorderSide(color: ColoriKickly.bordo)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              etichetta,
              style: const TextStyle(color: ColoriKickly.testoSecondario),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              valore,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: ColoriKickly.testo,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Allinea nome e valore delle due righe di costo.
  Widget _rigaCosto(String etichetta, String valore) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            etichetta,
            style: const TextStyle(color: ColoriKickly.testoSecondario),
          ),
          Text(
            valore,
            style: const TextStyle(
              color: ColoriKickly.testo,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Mostra il messaggio del Control e lascia disponibile il retry.
  Widget _messaggioErrore() {
    return Container(
      key: const Key('dettaglio_partita_errore'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoriKickly.errore.withValues(alpha: 0.1),
        border: Border.all(color: ColoriKickly.errore.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(_errore!, style: const TextStyle(color: ColoriKickly.errore)),
    );
  }

  /// Conferma l'esito positivo usando lo stato restituito dal Control.
  Widget _messaggioConferma() {
    return Container(
      key: const Key('dettaglio_partita_conferma'),
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoriKickly.accento.withValues(alpha: 0.1),
        border: Border.all(color: ColoriKickly.accento.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        'Partita pubblicata con successo. Stato: ${_partitaCreata!.stato}.',
        style: const TextStyle(
          color: ColoriKickly.accento,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
