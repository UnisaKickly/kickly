import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../strutture/domain/campo.dart';
import '../domain/gestione_partita_control.dart';
import '../domain/partita.dart';
import '../domain/prenotazione_control.dart';

/// Boundary per l'inserimento dei dati di una nuova partita (UI_PAR_2).
///
/// Riceve i Campi già caricati e delega validazione, disponibilità e calcolo
/// della quota a GestionePartitaControl, senza accedere ai Repository.
class FormCreazionePartita extends StatefulWidget {
  /// Crea il form con Control, Campi, Giocatore e l'eventuale Lega.
  const FormCreazionePartita({
    required this.gestionePartitaControl,
    required this.campi,
    required this.giocatoreId,
    this.legaId,
    this.nomeLega,
    super.key,
  });

  /// Coordina validazione, verifica dello slot e calcolo del riepilogo.
  final GestionePartitaControl gestionePartitaControl;

  /// Campi caricati dal chiamante tramite il relativo strato Control.
  final List<Campo> campi;

  /// Id del Giocatore autenticato, passato dal router tramite il provider.
  final String? giocatoreId;

  /// Lega preselezionata dal contesto, nulla per una partita senza Lega.
  final String? legaId;

  /// Nome della Lega preselezionata, mostrato nel riepilogo successivo.
  final String? nomeLega;

  @override
  /// Crea lo stato che conserva i dati inseriti durante richieste e retry.
  State<FormCreazionePartita> createState() => _FormCreazionePartitaState();
}

/// Stato del form: input, validazione, verifica slot ed errori del Control.
class _FormCreazionePartitaState extends State<FormCreazionePartita> {
  static final List<String> _tipologie =
      TipologiaPartita.valori
          .map((String valore) => valore.replaceFirst('v', 'vs'))
          .toList()
        ..sort(
          (String a, String b) =>
              int.parse(a.substring(0, a.indexOf('vs')))
                  .compareTo(int.parse(b.substring(0, b.indexOf('vs')))),
        );

  DateTime? _giorno;
  TimeOfDay? _ora;
  Campo? _campo;
  String? _tipologia = '5vs5';
  int _numPartecipantiRichiesti = 10;
  String _privacy = PrivacyPartita.privata;
  bool _caricamento = false;
  String? _erroreDataOra;
  String? _erroreCampo;
  String? _erroreTipologia;
  String? _errorePartecipanti;
  String? _erroreGenerale;
  SlotNonDisponibileException? _erroreSlot;

  /// Orari liberi del campo e del giorno scelti (UC_PAR_1 passo 2: il form
  /// "mostra disponibilita'"); null finche' non c'e' un campo.
  Future<List<DateTime>>? _slotLiberi;

  /// Giorno a cui si riferiscono gli orari liberi mostrati: quello scelto,
  /// oppure oggi finche' l'utente non ne sceglie uno.
  DateTime get _giornoDisponibilita {
    final DateTime? scelto = _giorno;
    if (scelto != null) return scelto;
    final DateTime adesso = DateTime.now();
    return DateTime(adesso.year, adesso.month, adesso.day);
  }

  /// Converte la tipologia selezionata nel formato persistito da Supabase.
  String? get _tipologiaDb {
    final String? tipologia = _tipologia;
    if (tipologia == null) return null;
    final String valore = tipologia.replaceFirst('vs', 'v');
    return TipologiaPartita.valori.contains(valore) ? valore : null;
  }

  /// Restituisce i soli campi con tipologia esattamente uguale a quella scelta.
  List<Campo> get _campiCompatibili {
    final String? tipologiaDb = _tipologiaDb;
    if (tipologiaDb == null) return const [];
    return widget.campi
        .where((Campo campo) => campo.tipologia == tipologiaDb)
        .toList();
  }

  /// Rilegge dal Control gli orari liberi del campo e del giorno correnti.
  /// Va chiamato quando cambiano campo o giorno e dopo uno slot occupato.
  void _aggiornaSlotLiberi() {
    final Campo? campo = _campo;
    _slotLiberi = campo == null
        ? null
        : widget.gestionePartitaControl.visualizzaSlotLiberi(
            campo.id,
            _giornoDisponibilita,
          );
  }

  /// Combina giorno e orario solo quando entrambi sono stati scelti.
  DateTime? get _dataOra {
    final DateTime? giorno = _giorno;
    final TimeOfDay? ora = _ora;
    if (giorno == null || ora == null) return null;
    return DateTime(
      giorno.year,
      giorno.month,
      giorno.day,
      ora.hour,
      ora.minute,
    );
  }

  /// Valida i dati tramite il Control e apre il riepilogo se lo slot è libero.
  ///
  /// Gli errori dei parametri vengono associati al relativo campo; gli errori
  /// di disponibilità offrono orari alternativi. Gli errori applicativi
  /// restano nel form, così il retry non perde gli input.
  Future<void> _richiediRiepilogo() async {
    setState(() {
      _caricamento = true;
      _erroreDataOra = null;
      _erroreCampo = null;
      _erroreTipologia = null;
      _errorePartecipanti = null;
      _erroreGenerale = null;
      _erroreSlot = null;
    });

    try {
      final riepilogo = await widget.gestionePartitaControl.richiediRiepilogo(
        dataOra: _dataOra,
        campo: _campo,
        tipologia: _tipologia,
        numPartecipantiRichiesti: _numPartecipantiRichiesti,
        privacy: _privacy,
        legaId: widget.legaId,
      );
      if (!mounted) return;

      final String? giocatoreId = widget.giocatoreId;
      if (giocatoreId == null) {
        setState(() {
          _caricamento = false;
          _erroreGenerale = 'Sessione scaduta: accedi di nuovo.';
        });
        return;
      }

      await context.push<void>(
        '/partite/nuova/riepilogo',
        extra: <String, Object?>{
          'gestionePartitaControl': widget.gestionePartitaControl,
          'dataOra': _dataOra!,
          'campo': _campo!,
          'tipologia': _tipologia!,
          'numPartecipantiRichiesti': _numPartecipantiRichiesti,
          'privacy': _privacy,
          'legaId': widget.legaId,
          'nomeLega': widget.nomeLega,
          'giocatoreId': giocatoreId,
          'tariffaOraria': riepilogo.tariffaOraria,
          'quotaIndividuale': riepilogo.quotaIndividuale,
        },
      );
    } on ParametriPartitaNonValidiException catch (errore) {
      _mostraErrore(() => _assegnaErroreCampo(errore.campo, errore.message));
    } on SlotNonDisponibileException catch (errore) {
      _mostraErrore(() {
        _erroreSlot = errore;
        _aggiornaSlotLiberi();
      });
    } on AppException catch (errore) {
      _mostraErrore(() => _erroreGenerale = errore.message);
    } finally {
      if (mounted && _caricamento) {
        setState(() => _caricamento = false);
      }
    }
  }

  /// Associa l'errore del Control al campo indicato dal contratto di dominio.
  void _assegnaErroreCampo(String campo, String messaggio) {
    switch (campo) {
      case ParametriPartitaNonValidiException.campoDataOra:
        _erroreDataOra = messaggio;
      case ParametriPartitaNonValidiException.campoCampo:
        _erroreCampo = messaggio;
      case ParametriPartitaNonValidiException.campoTipologia:
        _erroreTipologia = messaggio;
      case ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti:
        _errorePartecipanti = messaggio;
      default:
        _erroreGenerale = messaggio;
    }
  }

  /// Applica un errore solo se il form è ancora visibile.
  void _mostraErrore(VoidCallback assegna) {
    if (!mounted) return;
    setState(() {
      _caricamento = false;
      assegna();
    });
  }

  /// Mostra gli errori inline del singolo campo dopo la risposta del Control.
  void _pulisciErroriCampo() {
    _erroreDataOra = null;
    _erroreCampo = null;
    _erroreTipologia = null;
    _errorePartecipanti = null;
    _erroreSlot = null;
    _erroreGenerale = null;
  }

  /// Apre il selettore del giorno mantenendo l'eventuale ora già scelta.
  Future<void> _selezionaGiorno() async {
    final DateTime adesso = DateTime.now();
    final DateTime? scelto = await showDatePicker(
      context: context,
      initialDate: _giorno ?? adesso,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (!mounted || scelto == null) return;
    setState(() {
      _giorno = DateTime(scelto.year, scelto.month, scelto.day);
      _pulisciErroriCampo();
      _aggiornaSlotLiberi();
    });
  }

  /// Apre il selettore dell'ora mantenendo l'eventuale giorno già scelto.
  Future<void> _selezionaOra() async {
    final TimeOfDay? scelta = await showTimePicker(
      context: context,
      initialTime: _ora ?? const TimeOfDay(hour: 20, minute: 0),
    );
    if (!mounted || scelta == null) return;
    setState(() {
      _ora = scelta;
      _pulisciErroriCampo();
    });
  }

  /// Aggiorna il numero richiesto senza superare i limiti rappresentabili.
  void _modificaNumero(int delta) {
    setState(() {
      _numPartecipantiRichiesti = (_numPartecipantiRichiesti + delta)
          .clamp(0, GestionePartitaControl.numMassimoPartecipanti)
          .toInt();
      _pulisciErroriCampo();
    });
  }

  /// Seleziona un orario alternativo e ripete la verifica dello slot.
  Future<void> _usaAlternativa(DateTime slot) async {
    setState(() {
      _giorno = DateTime(slot.year, slot.month, slot.day);
      _ora = TimeOfDay.fromDateTime(slot);
      _erroreSlot = null;
    });
    await _richiediRiepilogo();
  }

  /// Chiude il form o torna alla dashboard se la schermata è la radice.
  void _chiudi() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
  }

  /// Restituisce la data breve in italiano usata dal mock-up.
  String _formattaGiorno(DateTime giorno) {
    const List<String> giorni = [
      'Lun',
      'Mar',
      'Mer',
      'Gio',
      'Ven',
      'Sab',
      'Dom',
    ];
    const List<String> mesi = [
      'gen',
      'feb',
      'mar',
      'apr',
      'mag',
      'giu',
      'lug',
      'ago',
      'set',
      'ott',
      'nov',
      'dic',
    ];
    return '${giorni[giorno.weekday - 1]} ${giorno.day} '
        '${mesi[giorno.month - 1]}';
  }

  /// Orario a 24 ore ("15:00"): il formato italiano, uguale in tutta l'app e
  /// indipendente dalla lingua del dispositivo.
  String _hhmm(TimeOfDay ora) =>
      '${ora.hour.toString().padLeft(2, '0')}:'
      '${ora.minute.toString().padLeft(2, '0')}';

  /// Formatta gli importi in euro secondo la notazione italiana.
  String _formattaEuro(double importo) {
    return '€ ${importo.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  /// Costruisce la schermata di creazione con il riepilogo della quota.
  @override
  Widget build(BuildContext context) {
    final TextTheme testo = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Chiudi',
          onPressed: _chiudi,
          icon: const Icon(Icons.close),
        ),
        title: const Text('Crea partita'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _etichetta('TIPOLOGIA MATCH', testo),
                  _sceltaTipologia(),
                  if (_erroreTipologia != null) _testoErrore(_erroreTipologia!),
                  const SizedBox(height: 18),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: _selettoreGiorno()),
                      const SizedBox(width: 12),
                      Expanded(child: _selettoreOra()),
                    ],
                  ),
                  if (_erroreDataOra != null) _testoErrore(_erroreDataOra!),
                  const SizedBox(height: 16),
                  _etichetta('CENTRO SPORTIVO', testo),
                  _selezioneCampo(),
                  if (_erroreCampo != null) _testoErrore(_erroreCampo!),
                  if (_campo != null) _orariLiberi(testo),
                  const SizedBox(height: 16),
                  _etichetta('PARTECIPANTI RICHIESTI', testo),
                  _selezionePartecipanti(),
                  if (_errorePartecipanti != null)
                    _testoErrore(_errorePartecipanti!),
                  const SizedBox(height: 8),
                  Text(
                    'Organizzatore più '
                    '${_numPartecipantiRichiesti > 0 ? _numPartecipantiRichiesti - 1 : 0} '
                    'convocati. La raccolta delle quote parte a partita piena.',
                    style: testo.bodySmall?.copyWith(
                      color: ColoriKickly.testoSecondario,
                    ),
                  ),
                  const Divider(height: 32, color: ColoriKickly.bordo),
                  _selezionePrivacy(testo),
                  if (_erroreSlot != null) _messaggioSlot(),
                  if (_erroreGenerale != null) _messaggioGenerale(),
                  if (_campiCompatibili.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        _tipologia == null
                            ? 'Seleziona una tipologia per vedere i campi disponibili.'
                            : 'Nessun campo disponibile per la tipologia selezionata.',
                        style: const TextStyle(color: ColoriKickly.errore),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tariffa del campo',
                    style: TextStyle(color: ColoriKickly.testoSecondario),
                  ),
                  Text(
                    _campo == null
                        ? '—'
                        : '${_formattaEuro(_campo!.tariffaOraria)} / ora',
                    style: const TextStyle(
                      color: ColoriKickly.testo,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4),
                child: Text(
                  'La quota individuale esatta sarà calcolata dal Control '
                  'nel riepilogo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ColoriKickly.testoSecondario,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed:
                    _caricamento ||
                        widget.campi.isEmpty ||
                        (_tipologia != null && _campiCompatibili.isEmpty)
                    ? null
                    : _richiediRiepilogo,
                child: _caricamento
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.black,
                        ),
                      )
                    : const Text('Crea partita'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Mostra un'etichetta maiuscola come negli altri form dell'app.
  Widget _etichetta(String testo, TextTheme tema) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(testo, style: tema.labelMedium),
    );
  }

  /// Mostra i formati ammessi dall'entity, nel formato leggibile del RAD.
  Widget _sceltaTipologia() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final String tipologia in _tipologie)
          ChoiceChip(
            label: Text(tipologia.replaceFirst('vs', ' vs ')),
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
            onSelected: _caricamento
                ? null
                : (bool selezionata) {
                    final String? nuovaTipologiaDb = selezionata
                        ? tipologia.replaceFirst('vs', 'v')
                        : null;
                    final bool resetCampo =
                        _campo != null && _campo!.tipologia != nuovaTipologiaDb;
                    setState(() {
                      _tipologia = selezionata ? tipologia : null;
                      if (resetCampo) {
                        _campo = null;
                        _ora = null;
                        _aggiornaSlotLiberi();
                      }
                      if (selezionata) {
                        // Il numero passa al minimo della tipologia (D7: 2n,
                        // es. 14 per il 7vs7): altrimenti resterebbe 10 e il
                        // form darebbe subito errore. Con "-" e "+" si puo'
                        // poi aggiustare.
                        _numPartecipantiRichiesti =
                            widget.gestionePartitaControl.numMinimoPartecipanti(
                              tipologia,
                            ) ??
                            _numPartecipantiRichiesti;
                      }
                      _pulisciErroriCampo();
                    });
                  },
          ),
      ],
    );
  }

  /// Mostra i pulsanti separati per la scelta del giorno e dell'orario.
  Widget _selettoreGiorno() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _etichetta('GIORNO', Theme.of(context).textTheme),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _caricamento ? null : _selezionaGiorno,
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              foregroundColor: ColoriKickly.testo,
              backgroundColor: ColoriKickly.campo,
              side: const BorderSide(color: ColoriKickly.bordo),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              _giorno == null ? 'Seleziona data' : _formattaGiorno(_giorno!),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  /// Mostra il pulsante di selezione dell'orario.
  Widget _selettoreOra() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _etichetta('INIZIO', Theme.of(context).textTheme),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _caricamento ? null : _selezionaOra,
            style: OutlinedButton.styleFrom(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              foregroundColor: ColoriKickly.testo,
              backgroundColor: ColoriKickly.campo,
              side: const BorderSide(color: ColoriKickly.bordo),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              _ora == null ? 'Seleziona ora' : _hhmm(_ora!),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  /// Permette di scegliere uno dei Campi ricevuti dal chiamante.
  Widget _selezioneCampo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<Campo>(
          key: const Key('form_creazione_partita_campo'),
          initialValue: _campo,
          isExpanded: true,
          decoration: InputDecoration(
            hintText: _tipologia == null
                ? 'Seleziona prima una tipologia'
                : _campiCompatibili.isEmpty
                ? 'Nessun campo per questa tipologia'
                : 'Seleziona un campo',
            errorText: _erroreCampo,
          ),
          items: [
            for (final Campo campo in _campiCompatibili)
              DropdownMenuItem<Campo>(
                value: campo,
                child: Text(
                  '${campo.nome} - ${campo.ubicazione}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged:
              _caricamento || _tipologia == null || _campiCompatibili.isEmpty
              ? null
              : (Campo? campo) {
                  setState(() {
                    _campo = campo;
                    _pulisciErroriCampo();
                    _aggiornaSlotLiberi();
                  });
                },
        ),
        if (_campo != null)
          Padding(
            padding: const EdgeInsets.only(left: 4, top: 8),
            child: Text(
              '${_campo!.ubicazione} · tariffa '
              '${_formattaEuro(_campo!.tariffaOraria)} per 60 minuti',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  /// Mostra il contatore dei partecipanti richiesti, inclusivo dell'organizzatore.
  Widget _selezionePartecipanti() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _pulsanteNumero(
          icona: Icons.remove,
          etichetta: 'Riduci partecipanti',
          abilitato: !_caricamento && _numPartecipantiRichiesti > 0,
          onPressed: () => _modificaNumero(-1),
        ),
        Text(
          '$_numPartecipantiRichiesti',
          style: const TextStyle(
            color: ColoriKickly.testo,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        _pulsanteNumero(
          icona: Icons.add,
          etichetta: 'Aumenta partecipanti',
          abilitato:
              !_caricamento &&
              _numPartecipantiRichiesti <
                  GestionePartitaControl.numMassimoPartecipanti,
          onPressed: () => _modificaNumero(1),
        ),
      ],
    );
  }

  /// Costruisce uno dei pulsanti circolari del contatore.
  Widget _pulsanteNumero({
    required IconData icona,
    required String etichetta,
    required bool abilitato,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      tooltip: etichetta,
      onPressed: abilitato ? onPressed : null,
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        side: const BorderSide(color: ColoriKickly.bordo),
        shape: const CircleBorder(),
      ),
      icon: Icon(icona, color: ColoriKickly.testo),
    );
  }

  /// Imposta la privacy tramite la checkbox "Partita privata" del mock-up
  /// UI_PAR_2. L'etichetta resta sempre la stessa (cambia solo la spiegazione
  /// sotto), cosi' non si scambia il nome della scelta con il suo stato.
  ///
  /// Una partita di lega e' sempre privata (visibile ai soli membri): il
  /// database vieta "pubblica" con una lega (D24), quindi la casella resta
  /// spuntata e non modificabile.
  Widget _selezionePrivacy(TextTheme testo) {
    final bool inLega = widget.legaId != null;
    final bool privata = inLega || _privacy == PrivacyPartita.privata;
    final String spiegazione = inLega
        ? 'Le partite di una lega sono visibili solo ai suoi membri.'
        : privata
        ? 'Accesso consentito solo su invito diretto. '
              'I posti liberi non compaiono nella bacheca pubblica.'
        : 'Visibile a tutti nella bacheca pubblica: chiunque puo\' '
              'unirsi finche\' ci sono posti.';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          key: const Key('form_creazione_partita_privata'),
          value: privata,
          activeColor: ColoriKickly.accento,
          checkColor: Colors.black,
          onChanged: _caricamento || inLega
              ? null
              : (bool? selezionata) {
                  setState(() {
                    _privacy = selezionata == true
                        ? PrivacyPartita.privata
                        : PrivacyPartita.pubblica;
                  });
                },
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Partita privata',
                  style: testo.titleSmall?.copyWith(
                    color: ColoriKickly.testo,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(spiegazione, style: testo.bodySmall),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Numero di giorni proposti nella striscia della disponibilita'.
  static const int _giorniProposti = 14;

  /// Abbreviazioni dei giorni (lun = 1) e dei mesi per la striscia.
  static const List<String> _nomiGiorni = [
    'LUN',
    'MAR',
    'MER',
    'GIO',
    'VEN',
    'SAB',
    'DOM',
  ];
  static const List<String> _nomiMesi = [
    'gen',
    'feb',
    'mar',
    'apr',
    'mag',
    'giu',
    'lug',
    'ago',
    'set',
    'ott',
    'nov',
    'dic',
  ];

  /// Mostra la disponibilita' del campo scelto come un calendario: una
  /// striscia di giorni da scorrere e, sotto, gli orari liberi del giorno
  /// raggruppati in mattina, pomeriggio e sera. Toccando un giorno o un orario
  /// si imposta la data di inizio; per un giorno piu' lontano resta il
  /// selettore "GIORNO". Gli orari occupati o fuori dagli orari del campo non
  /// compaiono; la verifica definitiva resta quella di "Crea partita"
  /// (UC_PAR_1 passo 2).
  Widget _orariLiberi(TextTheme testo) {
    final DateTime giorno = _giornoDisponibilita;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        key: const Key('form_creazione_partita_orari_liberi'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _etichetta('DISPONIBILITÀ DEL CAMPO', testo),
          _stricciaGiorni(),
          const SizedBox(height: 12),
          _etichetta(
            'ORARI LIBERI · ${_formattaGiorno(giorno).toUpperCase()}',
            testo,
          ),
          FutureBuilder<List<DateTime>>(
            key: ValueKey('${_campo!.id}|$giorno'),
            future: _slotLiberi,
            builder: (BuildContext context, AsyncSnapshot<List<DateTime>> snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              if (snap.hasError) {
                final Object errore = snap.error!;
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        errore is AppException
                            ? errore.message
                            : AppException.unexpected().message,
                        style: const TextStyle(color: ColoriKickly.errore),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(_aggiornaSlotLiberi),
                      child: const Text('Riprova'),
                    ),
                  ],
                );
              }
              final List<DateTime> orari = snap.data ?? const <DateTime>[];
              if (orari.isEmpty) {
                return Text(
                  'Nessun orario libero in questo giorno per il campo scelto. '
                  'Prova un altro giorno o un altro campo.',
                  key: const Key('form_creazione_partita_nessun_orario'),
                  style: testo.bodySmall?.copyWith(
                    color: ColoriKickly.testoSecondario,
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fasciaOraria(
                    'MATTINA',
                    orari.where((DateTime o) => o.hour < 12).toList(),
                  ),
                  _fasciaOraria(
                    'POMERIGGIO',
                    orari
                        .where((DateTime o) => o.hour >= 12 && o.hour < 18)
                        .toList(),
                  ),
                  _fasciaOraria(
                    'SERA',
                    orari.where((DateTime o) => o.hour >= 18).toList(),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// Striscia orizzontale dei prossimi giorni, in stile calendario: ogni
  /// giorno e' una cella con giorno della settimana, numero e mese.
  Widget _stricciaGiorni() {
    final DateTime adesso = DateTime.now();
    final DateTime oggi = DateTime(adesso.year, adesso.month, adesso.day);
    return SizedBox(
      height: 76,
      child: ListView.separated(
        key: const Key('form_creazione_partita_striscia_giorni'),
        scrollDirection: Axis.horizontal,
        itemCount: _giorniProposti,
        separatorBuilder: (BuildContext _, int indice) =>
            const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int indice) {
          // `DateTime(y, m, d + n)` salta correttamente i cambi di mese e
          // dell'ora legale, a differenza di `add(Duration(days: n))`.
          final DateTime giorno = DateTime(
            oggi.year,
            oggi.month,
            oggi.day + indice,
          );
          final bool scelto =
              _giorno != null &&
              _giorno!.year == giorno.year &&
              _giorno!.month == giorno.month &&
              _giorno!.day == giorno.day;
          final Color testoCella = scelto ? Colors.black : ColoriKickly.testo;
          return Material(
            color: scelto ? ColoriKickly.accento : ColoriKickly.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: scelto
                    ? ColoriKickly.accento
                    : indice == 0
                    ? ColoriKickly.accento.withValues(alpha: 0.6)
                    : ColoriKickly.bordo,
              ),
            ),
            child: InkWell(
              key: Key(
                'form_creazione_partita_giorno_'
                '${giorno.year}-${giorno.month}-${giorno.day}',
              ),
              borderRadius: BorderRadius.circular(12),
              onTap: _caricamento
                  ? null
                  : () => setState(() {
                      _giorno = giorno;
                      _pulisciErroriCampo();
                      _aggiornaSlotLiberi();
                    }),
              child: SizedBox(
                width: 56,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      indice == 0 ? 'OGGI' : _nomiGiorni[giorno.weekday - 1],
                      style: TextStyle(
                        color: testoCella,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Text(
                      '${giorno.day}',
                      style: TextStyle(
                        color: testoCella,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _nomiMesi[giorno.month - 1],
                      style: TextStyle(color: testoCella, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Gruppo di orari liberi (mattina, pomeriggio o sera) in una griglia di
  /// quattro colonne; non mostra nulla se il gruppo e' vuoto.
  Widget _fasciaOraria(String titolo, List<DateTime> orari) {
    if (orari.isEmpty) return const SizedBox.shrink();
    const int colonne = 4;
    const double spazio = 8;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titolo,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: ColoriKickly.testoSecondario,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints vincoli) {
              final double larghezza =
                  (vincoli.maxWidth - spazio * (colonne - 1)) / colonne;
              return Wrap(
                spacing: spazio,
                runSpacing: spazio,
                children: [
                  for (final DateTime orario in orari)
                    SizedBox(
                      width: larghezza,
                      height: 40,
                      child: _cellaOrario(orario),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// Cella di un orario libero: evidenziata se e' quello scelto.
  Widget _cellaOrario(DateTime orario) {
    final TimeOfDay ora = TimeOfDay.fromDateTime(orario);
    final bool scelto = _ora != null && _giorno != null && _ora == ora;
    return Material(
      color: scelto ? ColoriKickly.accento : ColoriKickly.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: scelto ? ColoriKickly.accento : ColoriKickly.bordo,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _caricamento
            ? null
            : () => setState(() {
                _giorno = DateTime(orario.year, orario.month, orario.day);
                _ora = ora;
                _pulisciErroriCampo();
              }),
        child: Center(
          child: Text(
            _hhmm(ora),
            style: TextStyle(
              color: scelto ? Colors.black : ColoriKickly.testo,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }

  /// Mostra il messaggio dello slot occupato e i suggerimenti selezionabili.
  Widget _messaggioSlot() {
    final SlotNonDisponibileException errore = _erroreSlot!;
    return Container(
      key: const Key('form_creazione_partita_slot_non_disponibile'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoriKickly.errore.withValues(alpha: 0.1),
        border: Border.all(color: ColoriKickly.errore.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            errore.message,
            style: const TextStyle(
              color: ColoriKickly.errore,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Scegli un altro orario oppure seleziona un altro campo.',
            style: TextStyle(color: ColoriKickly.testoSecondario),
          ),
          if (errore.slotAlternativi.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final DateTime alternativa in errore.slotAlternativi)
                  OutlinedButton(
                    onPressed: _caricamento
                        ? null
                        : () => _usaAlternativa(alternativa),
                    child: Text(_hhmm(TimeOfDay.fromDateTime(alternativa))),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Mostra l'errore applicativo con un'azione per riprovare senza azzerare il form.
  Widget _messaggioGenerale() {
    return Container(
      key: const Key('form_creazione_partita_errore'),
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoriKickly.errore.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _erroreGenerale!,
              style: const TextStyle(color: ColoriKickly.errore),
            ),
          ),
          TextButton(
            onPressed: _caricamento ? null : _richiediRiepilogo,
            child: const Text('Riprova'),
          ),
        ],
      ),
    );
  }

  /// Rende visibile un errore di validazione sotto il controllo corrispondente.
  Widget _testoErrore(String messaggio) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 6),
      child: Text(
        messaggio,
        style: const TextStyle(color: ColoriKickly.errore, fontSize: 12),
      ),
    );
  }
}
