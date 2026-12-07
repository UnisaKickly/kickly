import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/provider/gestione_partecipazione_provider.dart';
import '../../../core/provider/gestione_partita_provider.dart';
import '../../../core/provider/gestione_transazioni_provider.dart';
import '../../../core/provider/voto_mvp_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../../pagamenti/domain/gestione_transazioni_control.dart';
import '../../pagamenti/domain/quota.dart';
import '../../pagamenti/presentation/sezione_rimborso.dart';
import '../../strutture/domain/campo.dart';
import '../domain/gestione_partita_control.dart';
import '../domain/gestione_partecipazione_control.dart';
import '../domain/partecipazione.dart';
import '../domain/partita.dart';
import '../domain/prenotazione_control.dart';

/// Mostra il riepilogo di creazione o il dettaglio RSVP di una partita.
class DettaglioPartita extends ConsumerStatefulWidget {
  /// Crea il riepilogo con i dati trasferiti da FormCreazionePartita.
  const DettaglioPartita({
    required GestionePartitaControl gestionePartitaControl,
    required DateTime dataOra,
    required Campo campo,
    required String tipologia,
    required int numPartecipantiRichiesti,
    required String privacy,
    required String giocatoreId,
    required double tariffaOraria,
    required double quotaIndividuale,
    String? legaId,
    String? nomeLega,
    Key? key,
  }) : this._(
         gestionePartitaControl: gestionePartitaControl,
         partita: null,
         dataOraRiepilogo: dataOra,
         campo: campo,
         tipologiaRiepilogo: tipologia,
         numPartecipantiRiepilogo: numPartecipantiRichiesti,
         privacy: privacy,
         giocatoreId: giocatoreId,
         tariffaOraria: tariffaOraria,
         quotaIndividuale: quotaIndividuale,
         legaId: legaId,
         nomeLega: nomeLega,
         modalitaRsvp: false,
         key: key,
       );

  /// Crea il dettaglio RSVP usando l'entity e i metadati non inclusi in essa.
  const DettaglioPartita.rsvp({
    required Partita partita,
    required Campo? campo,
    required double? tariffaOraria,
    required double? quotaIndividuale,
    String? nomeLega,
    Key? key,
  }) : this._(
         gestionePartitaControl: null,
         partita: partita,
         dataOraRiepilogo: null,
         campo: campo,
         tipologiaRiepilogo: null,
         numPartecipantiRiepilogo: null,
         privacy: null,
         giocatoreId: null,
         tariffaOraria: tariffaOraria,
         quotaIndividuale: quotaIndividuale,
         legaId: null,
         nomeLega: nomeLega,
         modalitaRsvp: true,
         key: key,
       );

  /// Inizializza i dati condivisi dalle due modalità della schermata.
  const DettaglioPartita._({
    required this._gestionePartitaControl,
    required this._partita,
    required this._dataOraRiepilogo,
    required this.campo,
    required this._tipologiaRiepilogo,
    required this._numPartecipantiRiepilogo,
    required this._privacy,
    required this._giocatoreId,
    required this.tariffaOraria,
    required this.quotaIndividuale,
    required this.legaId,
    required this.nomeLega,
    required this._modalitaRsvp,
    super.key,
  });

  /// Control che finalizza atomicamente la Partita e la Prenotazione.
  final GestionePartitaControl? _gestionePartitaControl;

  /// Espone il Control di creazione alle operazioni del riepilogo.
  GestionePartitaControl? get gestionePartitaControl => _gestionePartitaControl;

  /// Entity completa, fonte dei dati e dello stato nella modalità RSVP.
  final Partita? _partita;

  /// Restituisce la partita ricevuta dalla rotta RSVP.
  Partita? get partita => _partita;

  /// Dati del riepilogo o dell'entity, secondo la modalità della schermata.
  final DateTime? _dataOraRiepilogo;

  /// Restituisce la data e ora dalla Partita RSVP o dal riepilogo UI_PAR_3.
  DateTime get dataOra => _partita?.dataOra ?? _dataOraRiepilogo!;

  /// Campo scelto per la partita. Nel dettaglio RSVP e' null se la partita non
  /// ha una Prenotazione (KCK-403): il riepilogo di creazione lo valorizza sempre.
  final Campo? campo;

  /// Tipologia per il riepilogo o per l'entity RSVP.
  final String? _tipologiaRiepilogo;

  /// Restituisce la tipologia dalla Partita RSVP o dal riepilogo UI_PAR_3.
  String get tipologia => _partita?.tipologia ?? _tipologiaRiepilogo!;

  /// Numero richiesto di partecipanti per il riepilogo o l'entity RSVP.
  final int? _numPartecipantiRiepilogo;

  /// Restituisce il numero di partecipanti richiesto dalla fonte della modalità.
  int get numPartecipantiRichiesti =>
      _partita?.numPartecipantiRichiesti ?? _numPartecipantiRiepilogo!;

  /// Privacy selezionata, uno dei valori di [PrivacyPartita].
  final String? _privacy;

  /// Restituisce la privacy usata nel riepilogo di creazione.
  String? get privacy => _privacy;

  /// Giocatore autenticato che organizza la partita.
  final String? _giocatoreId;

  /// Restituisce l'organizzatore dall'entity o dai dati di UI_PAR_3.
  String? get giocatoreId => _partita?.giocatoreId ?? _giocatoreId;

  /// Tariffa oraria restituita da `richiediRiepilogo`.
  /// Null nel dettaglio RSVP di una partita senza Prenotazione (KCK-403).
  final double? tariffaOraria;

  /// Quota individuale calcolata da `GestionePartitaControl`.
  /// Null nel dettaglio RSVP di una partita senza Prenotazione (KCK-403).
  final double? quotaIndividuale;

  /// Identificativo della Lega usato nel riepilogo di creazione, se presente.
  final String? legaId;

  /// Nome della Lega preselezionata, se presente.
  final String? nomeLega;

  final bool _modalitaRsvp;

  @override
  /// Crea lo stato per il riepilogo o per le azioni RSVP.
  ConsumerState<DettaglioPartita> createState() => _DettaglioPartitaState();
}

/// Gestisce caricamento, aggiornamenti realtime ed errori della schermata.
class _DettaglioPartitaState extends ConsumerState<DettaglioPartita> {
  bool _caricamento = false;
  String? _errore;
  Partita? _partitaCreata;
  late Stream<int>? _streamPostiDisponibili;
  late Future<bool>? _partecipazioneConfermata;
  late Future<Quota?>? _quotaGiocatore;
  bool _invioRsvpInCorso = false;
  bool? _confermaInCorso;
  String? _erroreRsvp;
  String? _esitoRsvp;
  int? _postiDisponibiliDaRsvp;
  String? _statoPartitaDaRsvp;
  int? _ultimoNumeroPostiStream;
  int? _ultimoNumeroPostiOsservati;

  /// Risposta RSVP del Giocatore autenticato (`RispostaStato`), oppure null se
  /// non ha mai risposto. Un ritiro di una sessione precedente vale come "mai
  /// risposto" (decisione del PM su KCK-391): il Control non legge
  /// `rispostaStato`, solo se la presenza e' confermata.
  String? _rispostaGiocatore;

  /// Vero quando l'iscrizione del Giocatore e' nota (lettura riuscita o esito
  /// di un RSVP). Finche' e' falso i pulsanti restano come prima di KCK-391 e
  /// decide il server (D8).
  bool _iscrizioneLetta = false;

  /// Ultimo numero di posti liberi letto dallo stream: la barra dei pulsanti
  /// sta fuori dalla card che ascolta lo stream (a singola sottoscrizione) e
  /// si aggiorna con questo valore per sapere se la partita e' al completo.
  final ValueNotifier<int?> _postiCorrenti = ValueNotifier<int?>(null);

  /// Vero dopo un annullamento eseguito da questa schermata (anche con
  /// rimborso non riuscito, perche' la partita e' comunque Annullata).
  bool _annullataInQuestaSchermata = false;

  /// Impedisce invii doppi mentre gestisciAnnullamento e' in corso.
  bool _annullamentoInCorso = false;

  /// Esito positivo dell'annullamento da mostrare all'Organizzatore.
  String? _esitoAnnullamento;

  /// Errore dell'annullamento da mostrare all'Organizzatore.
  String? _erroreAnnullamento;

  /// Unica condizione "partita annullata" della schermata (RF_PAR_3): vale sia
  /// dopo l'annullamento fatto qui sia per una partita aperta gia' Annullata.
  /// Tutte le azioni RSVP, di pagamento e di annullamento leggono solo questa.
  bool get _partitaAnnullata =>
      _annullataInQuestaSchermata ||
      widget.partita?.stato == StatoPartita.annullata;

  /// Vero se la partita accetta ancora risposte RSVP: solo da Aperta o
  /// Completa (il server rifiuta le altre con "La partita non accetta piu'
  /// risposte"); cosi' i pulsanti non restano attivi su una partita
  /// Confermata, Conclusa o Annullata.
  bool get _accettaRisposte {
    final String? stato = widget.partita?.stato;
    return !_partitaAnnullata &&
        (stato == StatoPartita.aperta || stato == StatoPartita.completa);
  }

  @override
  /// Avvia le letture RSVP e le azioni disponibili solo nella modalità dettaglio.
  void initState() {
    super.initState();
    if (!widget._modalitaRsvp) {
      _streamPostiDisponibili = null;
      _partecipazioneConfermata = null;
      _quotaGiocatore = null;
      return;
    }

    final partita = widget.partita!;
    final control = ref.read(gestionePartecipazioneControlProvider);
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    _streamPostiDisponibili = control.osservaPostiDisponibili(partita.id);
    _partecipazioneConfermata =
        partita.stato == StatoPartita.conclusa && idGiocatore != null
        ? _votoMvpDisponibile(control, partita.id, idGiocatore)
        : Future<bool>.value(false);
    _quotaGiocatore = _leggiQuotaGiocatore();
    if (_accettaRisposte && idGiocatore != null) {
      _leggiRispostaGiocatore(control, partita.id, idGiocatore);
    }
  }

  @override
  /// Libera il valore condiviso con la barra dei pulsanti RSVP.
  void dispose() {
    _postiCorrenti.dispose();
    super.dispose();
  }

  /// Legge se il Giocatore ha gia' confermato la presenza (KCK-391), per
  /// decidere quali pulsanti RSVP mostrare a partita Completa.
  ///
  /// Usa GestionePartecipazioneControl.haPartecipazioneConfermata (D26). Se la
  /// lettura fallisce l'iscrizione resta non nota: i pulsanti restano
  /// disponibili e decide il server (D8). Un RSVP gia' arrivato ha la
  /// precedenza su questa lettura, che potrebbe essere precedente.
  Future<void> _leggiRispostaGiocatore(
    GestionePartecipazioneControl control,
    String partitaId,
    String idGiocatore,
  ) async {
    final bool? confermata = await Future<bool>.sync(
      () => control.haPartecipazioneConfermata(partitaId, idGiocatore),
    ).then<bool?>((bool valore) => valore, onError: (Object _) => null);
    if (!mounted || confermata == null) return;
    if (_iscrizioneLetta || _invioRsvpInCorso) return;
    setState(() {
      _iscrizioneLetta = true;
      _rispostaGiocatore = confermata ? RispostaStato.confermata : null;
    });
  }

  /// Vero se la partita non ha posti liberi (stato Completa dello statechart).
  ///
  /// Stessa regola della card «Squadra convocata»: prima l'esito dell'ultimo
  /// RSVP, poi l'ultimo valore dello stream, infine lo stato con cui la
  /// partita e' stata aperta.
  bool get _partitaAlCompleto {
    if (_statoPartitaDaRsvp != null) {
      return _statoPartitaDaRsvp == StatoPartita.completa;
    }
    final int? posti = _postiDisponibiliDaRsvp ?? _postiCorrenti.value;
    if (posti != null) return posti == 0;
    return widget.partita?.stato == StatoPartita.completa;
  }

  /// Passa alla barra dei pulsanti il numero di posti letto dallo stream,
  /// dopo il frame: durante la build non si puo' notificare un altro widget.
  void _pubblicaPostiCorrenti(int posti) {
    if (_postiCorrenti.value == posti) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _postiCorrenti.value = posti;
    });
  }

  /// Vero se il comando «Vota l'MVP» va mostrato (KCK-383, TC_4.1_4).
  ///
  /// Serve la partecipazione confermata e la votazione ancora aperta: se il
  /// Control di voto segnala `votazione_chiusa` il comando non e' disponibile,
  /// invece di far aprire la schermata di voto per poi rifiutarla.
  Future<bool> _votoMvpDisponibile(
    GestionePartecipazioneControl control,
    String partitaId,
    String idGiocatore,
  ) async {
    if (!await control.haPartecipazioneConfermata(partitaId, idGiocatore)) {
      return false;
    }
    try {
      await ref
          .read(votoMVPControlProvider)
          .caricaGiocatoriVotabili(partitaId, idGiocatore);
      return true;
    } on AppException catch (errore) {
      return errore.code != 'votazione_chiusa';
    }
  }

  /// Legge la quota del Giocatore autenticato, oppure null se non autenticato.
  Future<Quota?> _leggiQuotaGiocatore() {
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    if (idGiocatore == null) return Future<Quota?>.value(null);

    return ref
        .read(gestioneTransazioniControlProvider)
        .leggiQuotaGiocatore(
          partitaId: widget.partita!.id,
          idGiocatore: idGiocatore,
        );
  }

  /// Rilegge la quota quando il contatore raggiunge zero, senza aggiornare lo
  /// stato durante la build o ripetere l'aggiornamento ai rebuild successivi.
  void _aggiornaQuotaSePartitaCompleta(int postiDisponibili) {
    final int? postiPrecedenti = _ultimoNumeroPostiOsservati;
    _ultimoNumeroPostiOsservati = postiDisponibili;
    if (postiDisponibili != 0 || postiPrecedenti == 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _quotaGiocatore = _leggiQuotaGiocatore();
      });
    });
  }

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
      final risultato = await widget.gestionePartitaControl!.finalizzaCreazione(
        dataOra: widget.dataOra,
        campoId: widget.campo!.id,
        tipologia: widget.tipologia,
        numPartecipantiRichiesti: widget.numPartecipantiRichiesti,
        privacy: widget.privacy!,
        legaId: widget.legaId,
        giocatoreId: widget.giocatoreId!,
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

  /// Apre il dettaglio della partita appena pubblicata (UI_PAR_4).
  ///
  /// Ordine delle chiamate (nessun sequence diagram): DettaglioPartita ->
  /// GestionePartitaControl.visualizzaDettaglioPartita -> PartitaRepository,
  /// PrenotazioneRepository e GestioneCampiControl. Si chiudono il riepilogo
  /// e il modulo di creazione (chi li aveva aperti ricarica le sue partite),
  /// poi si apre il dettaglio: "Indietro" torna alla schermata di partenza
  /// (Partite o dashboard della lega) e non al modulo, che creerebbe una
  /// seconda partita.
  Future<void> _vaiAllaPartita() async {
    final Partita? creata = _partitaCreata;
    if (creata == null || _caricamento) return;
    final GoRouter router = GoRouter.of(context);
    final NavigatorState navigator = Navigator.of(context);
    setState(() {
      _caricamento = true;
      _errore = null;
    });
    try {
      final dati = await widget.gestionePartitaControl!
          .visualizzaDettaglioPartita(creata.id);
      if (!mounted) return;
      // Chiude il riepilogo e, sotto, il modulo di creazione.
      navigator.pop();
      if (navigator.canPop()) navigator.pop();
      // Il riepilogo e' gia' chiuso: non si attende la chiusura del dettaglio.
      unawaited(
        router.push(
          '/partite/${dati.partita.id}',
          extra: <String, Object?>{
            'partita': dati.partita,
            'campo': dati.campo,
            'tariffaOraria': dati.tariffaOraria,
            'quotaIndividuale': dati.quotaIndividuale,
            'nomeLega': widget.nomeLega,
          },
        ),
      );
    } on AppException catch (errore) {
      _mostraErrore(errore.message);
    } on Object {
      _mostraErrore(AppException.unexpected().message);
    } finally {
      if (mounted && _caricamento) {
        setState(() => _caricamento = false);
      }
    }
  }

  /// Invia la conferma o il ritiro, conservando gli errori specifici e
  /// mostrando un messaggio generico per quelli imprevisti.
  Future<void> _inviaRisposta({required bool conferma}) async {
    if (_invioRsvpInCorso) return;

    setState(() {
      _invioRsvpInCorso = true;
      _confermaInCorso = conferma;
      _erroreRsvp = null;
      _esitoRsvp = null;
    });

    try {
      final control = ref.read(gestionePartecipazioneControlProvider);
      final partitaId = widget.partita!.id;
      final esito = conferma
          ? await control.confermaPresenza(partitaId)
          : await control.ritiraPresenza(partitaId);
      if (!mounted) return;
      // Presenza gia' confermata (TC_3.2_1): il Control restituisce l'esito
      // senza duplicare l'iscrizione; la Boundary mostra solo l'avviso.
      if (esito.esito == 'gia_confermata') {
        setState(() {
          _postiDisponibiliDaRsvp = esito.postiRimasti;
          _statoPartitaDaRsvp = esito.statoPartita;
          _iscrizioneLetta = true;
          _rispostaGiocatore = RispostaStato.confermata;
          _erroreRsvp = 'Hai già confermato la tua presenza a questa partita.';
        });
        return;
      }
      setState(() {
        _postiDisponibiliDaRsvp = esito.postiRimasti;
        _statoPartitaDaRsvp = esito.statoPartita;
        _esitoRsvp = conferma ? 'Presenza confermata.' : 'Presenza ritirata.';
        _iscrizioneLetta = true;
        _rispostaGiocatore = conferma
            ? RispostaStato.confermata
            : RispostaStato.ritirata;
        if (conferma) {
          _quotaGiocatore = _leggiQuotaGiocatore();
        }
      });
    } on PartitaAlCompletoException {
      // D8: la risposta non e' registrata. La partita e' Completa e il
      // Giocatore non e' iscritto, quindi al posto dei pulsanti compare
      // "Partita al completo" (un solo messaggio, non anche come errore).
      if (!mounted) return;
      setState(() {
        _postiDisponibiliDaRsvp = 0;
        _statoPartitaDaRsvp = StatoPartita.completa;
        _iscrizioneLetta = true;
        if (_rispostaGiocatore == RispostaStato.confermata) {
          _rispostaGiocatore = null;
        }
        _erroreRsvp = null;
        _esitoRsvp = null;
      });
    } on PartitaNonApertaException catch (errore) {
      _mostraErroreRsvp(errore.message);
    } on PartitaNonTrovataException catch (errore) {
      _mostraErroreRsvp(errore.message);
    } on AppException catch (errore) {
      _mostraErroreRsvp(errore.message);
    } on Object {
      _mostraErroreRsvp(AppException.unexpected().message);
    } finally {
      if (mounted) {
        setState(() {
          _invioRsvpInCorso = false;
          _confermaInCorso = null;
        });
      }
    }
  }

  /// Espone l'errore specifico del Control e rimuove l'eventuale successo.
  void _mostraErroreRsvp(String messaggio) {
    if (!mounted) return;
    setState(() {
      _erroreRsvp = messaggio;
      _esitoRsvp = null;
    });
  }

  /// Dice se mostrare "Annulla partita": chiede a
  /// GestionePartitaControl.verificaAnnullamento se l'utente puo' annullare,
  /// senza ripetere nella GUI i controlli su organizzatore, stato e 24 ore
  /// (TC_3.3_1-3, D5). Utente non autenticato o partita gia' annullata:
  /// pulsante nascosto.
  bool _annullamentoConsentito(
    GestionePartitaControl control,
    String? idGiocatore,
  ) {
    if (_partitaAnnullata || idGiocatore == null) return false;
    try {
      control.verificaAnnullamento(widget.partita!, idGiocatore);
      return true;
    } on AppException {
      return false;
    }
  }

  /// Spiega all'Organizzatore perche' manca "Annulla partita" quando il solo
  /// motivo e' il tempo limite (D5): il messaggio e' quello del Control, che
  /// resta l'unico a conoscere la regola delle 24 ore. Per gli altri casi
  /// (non organizzatore, stato non annullabile, gia' annullata) non si mostra
  /// niente: il comando non e' pertinente.
  String? _motivoAnnullamentoNegato(
    GestionePartitaControl control,
    String? idGiocatore,
  ) {
    if (_partitaAnnullata ||
        idGiocatore == null ||
        widget.partita!.giocatoreId != idGiocatore) {
      return null;
    }
    try {
      control.verificaAnnullamento(widget.partita!, idGiocatore);
      return null;
    } on TempoLimiteAnnullamentoScadutoException catch (errore) {
      return errore.message;
    } on AppException {
      return null;
    }
  }

  /// Chiede conferma prima dell'annullamento, che non si puo' annullare.
  /// Restituisce true solo se l'utente preme "Annulla partita".
  Future<bool> _confermaAnnullamento() async {
    final bool? conferma = await showDialog<bool>(
      context: context,
      builder: (BuildContext contestoDialog) => AlertDialog(
        content: const Text(
          'Annullare la partita? Lo slot verrà liberato e le eventuali quote '
          "versate saranno rimborsate. L'operazione non si può annullare.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(contestoDialog).pop(false),
            child: const Text('Indietro'),
          ),
          TextButton(
            onPressed: () => Navigator.of(contestoDialog).pop(true),
            style: TextButton.styleFrom(foregroundColor: ColoriKickly.errore),
            child: const Text('Annulla partita'),
          ),
        ],
      ),
    );
    return conferma ?? false;
  }

  /// Annulla la partita tramite GestionePartitaControl (RF_PAR_3), dopo la
  /// conferma, senza invii doppi.
  ///
  /// Con rimborso non riuscito la partita e' gia' Annullata: la schermata la
  /// mostra come tale e non propone di riprovare. Con errore di rete l'esito
  /// e' incerto, quindi si invita a riaprire il dettaglio invece di riprovare.
  Future<void> _annullaPartita() async {
    if (_annullamentoInCorso || _partitaAnnullata) return;
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    if (idGiocatore == null) return;

    final bool confermato = await _confermaAnnullamento();
    if (!confermato || !mounted || _annullamentoInCorso) return;

    setState(() {
      _annullamentoInCorso = true;
      _esitoAnnullamento = null;
      _erroreAnnullamento = null;
    });

    try {
      await ref
          .read(gestionePartitaControlProvider)
          .gestisciAnnullamento(widget.partita!.id, idGiocatore);
      if (!mounted) return;
      setState(() {
        _annullataInQuestaSchermata = true;
        _esitoAnnullamento = 'Partita annullata.';
      });
    } on AnnullamentoNonAutorizzatoException catch (errore) {
      _mostraErroreAnnullamento(errore.message);
    } on PartitaNonAnnullabileException catch (errore) {
      _mostraErroreAnnullamento(errore.message);
    } on TempoLimiteAnnullamentoScadutoException catch (errore) {
      _mostraErroreAnnullamento(errore.message);
    } on RimborsoNonRiuscitoException {
      if (!mounted) return;
      setState(() {
        _annullataInQuestaSchermata = true;
        _erroreAnnullamento =
            'Partita annullata, ma il rimborso delle quote non è riuscito: '
            'contatta il supporto.';
      });
    } on AppException catch (errore) {
      if (errore.code == 'network') {
        _mostraErroreAnnullamento(
          'Errore di rete: riapri il dettaglio e controlla se la partita '
          'risulta annullata.',
        );
      } else {
        _mostraErroreAnnullamento(errore.message);
      }
    } on Object {
      _mostraErroreAnnullamento(AppException.unexpected().message);
    } finally {
      if (mounted) {
        setState(() => _annullamentoInCorso = false);
      }
    }
  }

  /// Mostra l'errore dell'annullamento e rimuove l'eventuale esito positivo.
  void _mostraErroreAnnullamento(String messaggio) {
    if (!mounted) return;
    setState(() {
      _erroreAnnullamento = messaggio;
      _esitoAnnullamento = null;
    });
  }

  /// Ricrea lo stream dal Control dopo un errore temporaneo di lettura.
  void _riprovaLetturaPosti() {
    final control = ref.read(gestionePartecipazioneControlProvider);
    final partita = widget.partita!;
    setState(() {
      _erroreRsvp = null;
      _ultimoNumeroPostiOsservati = null;
      _ultimoNumeroPostiStream = null;
      _postiDisponibiliDaRsvp = null;
      _statoPartitaDaRsvp = null;
      _postiCorrenti.value = null;
      _streamPostiDisponibili = control.osservaPostiDisponibili(partita.id);
      _numeroRetryStream++;
    });
  }

  int _numeroRetryStream = 0;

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

  /// Dopo la pubblicazione "Indietro" chiude il riepilogo e il modulo di
  /// creazione e torna alla schermata di partenza: tornare al modulo
  /// permetterebbe di creare la stessa partita una seconda volta.
  void _chiudiDopoPubblicazione() {
    final NavigatorState navigator = Navigator.of(context);
    navigator.pop();
    if (navigator.canPop()) navigator.pop();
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
    // La data arriva dal database in UTC: si mostra nell'ora locale, la stessa
    // delle liste (altrimenti il dettaglio sarebbe sfasato di 1-2 ore).
    final DateTime locale = dataOra.toLocal();
    final String ora = locale.hour.toString().padLeft(2, '0');
    final String minuti = locale.minute.toString().padLeft(2, '0');
    return '${giorni[locale.weekday - 1]} ${locale.day} '
        '${mesi[locale.month - 1]} · $ora:$minuti';
  }

  /// Rende leggibile la tipologia nel formato mostrato da UI_PAR_3.
  String _formattaTipologia(String tipologia) {
    return tipologia.replaceFirst('vs', ' vs ');
  }

  /// Importo del dettaglio RSVP: «Non disponibile» se la partita non ha una
  /// Prenotazione (KCK-403), altrimenti in notazione italiana.
  String _formattaDato(double? importo) =>
      importo == null ? 'Non disponibile' : _formattaEuro(importo);

  /// Formattta gli importi restituiti dal Control in notazione italiana.
  String _formattaEuro(double importo) {
    return '€ ${importo.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  /// Costruisce i dati di riepilogo e le azioni prima della pubblicazione.
  @override
  Widget build(BuildContext context) {
    if (widget._modalitaRsvp) {
      return _buildDettaglioRsvp(context);
    }

    final bool partitaPubblica = widget.privacy == PrivacyPartita.pubblica;
    final String visibilita = partitaPubblica
        ? 'Pubblica'
        : widget.legaId == null
        ? 'Privata'
        : 'Privata · solo membri della lega';

    final Widget riepilogo = Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Indietro',
          onPressed: _partitaCreata == null
              ? _modificaDati
              : _chiudiDopoPubblicazione,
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
                        '${widget.campo!.nome} · ${widget.campo!.ubicazione}',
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
                        _formattaEuro(widget.tariffaOraria!),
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
                            _formattaEuro(widget.quotaIndividuale!),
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
                // Dopo la pubblicazione il comando porta alla partita creata,
                // cosi' il riepilogo non resta un vicolo cieco.
                onPressed: _caricamento
                    ? null
                    : _partitaCreata != null
                    ? _vaiAllaPartita
                    : _pubblicaPartita,
                child: _caricamento
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Theme.of(context).colorScheme.onPrimary,
                        ),
                      )
                    : Text(
                        _partitaCreata != null
                            ? 'Vai alla partita'
                            : _errore == null
                            ? 'Pubblica la partita'
                            : 'Riprova',
                      ),
              ),
              // Una partita gia' pubblicata non si modifica dal riepilogo:
              // tornare al modulo ne creerebbe un'altra.
              if (_partitaCreata == null) ...[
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
            ],
          ),
        ),
      ),
    );

    // Dopo la pubblicazione il tasto Indietro di sistema non torna al form
    // (la partita esiste gia'): chiude riepilogo e form come la freccia.
    return PopScope(
      canPop: _partitaCreata == null,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop && _partitaCreata != null) {
          _chiudiDopoPubblicazione();
        }
      },
      child: riepilogo,
    );
  }

  /// Mostra i dettagli e le azioni previste dal mock-up UI_PAR_4.
  Widget _buildDettaglioRsvp(BuildContext context) {
    final GestionePartitaControl gestionePartitaControl = ref.watch(
      gestionePartitaControlProvider,
    );
    final String? idGiocatore = ref.watch(idGiocatoreAutenticatoProvider)();
    final String? motivoAnnullamentoNegato = _motivoAnnullamentoNegato(
      gestionePartitaControl,
      idGiocatore,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Dettaglio partita')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Calcetto ${_formattaTipologia(widget.tipologia)}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (_partitaAnnullata)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Text(
                          'Annullata',
                          key: Key('dettaglio_partita_stato_annullata'),
                          style: TextStyle(
                            color: ColoriKickly.errore,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    _rigaDettaglio('Quando', _formattaDataOra(widget.dataOra)),
                    _rigaDettaglio(
                      'Dove',
                      widget.campo == null
                          ? 'Non disponibile'
                          : '${widget.campo!.nome} · ${widget.campo!.ubicazione}',
                    ),
                    _rigaDettaglio(
                      'Costo del campo',
                      _formattaDato(widget.tariffaOraria),
                    ),
                    _rigaDettaglio(
                      'Quota a giocatore',
                      _formattaDato(widget.quotaIndividuale),
                      ultimo: true,
                    ),
                  ],
                ),
              ),
            ),
            if (_annullamentoConsentito(gestionePartitaControl, idGiocatore))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  key: const Key('dettaglio_partita_annulla'),
                  onPressed: _annullamentoInCorso ? null : _annullaPartita,
                  style: TextButton.styleFrom(
                    foregroundColor: ColoriKickly.errore,
                  ),
                  child: _annullamentoInCorso
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: ColoriKickly.errore,
                          ),
                        )
                      : const Text('Annulla partita'),
                ),
              ),
            if (motivoAnnullamentoNegato != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  motivoAnnullamentoNegato,
                  key: const Key('dettaglio_partita_annullamento_negato'),
                  style: const TextStyle(
                    color: ColoriKickly.testoSecondario,
                    fontSize: 12,
                  ),
                ),
              ),
            if (_esitoAnnullamento != null)
              _messaggioConfermaRsvp(
                _esitoAnnullamento!,
                key: const Key('dettaglio_partita_annullamento_esito'),
              ),
            if (_erroreAnnullamento != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: _messaggioErroreRsvp(
                  _erroreAnnullamento!,
                  key: const Key('dettaglio_partita_annullamento_errore'),
                ),
              ),
            if (_partitaAnnullata)
              SezioneRimborso(partitaId: widget.partita!.id),
            const SizedBox(height: 12),
            // La chiave tiene la card (e il suo StreamBuilder, che ascolta
            // uno stream a singola sottoscrizione) alla stessa posizione anche
            // quando sopra compaiono o spariscono banner: ListView abbina i
            // figli per posizione e senza chiave la card verrebbe ricreata,
            // con l'errore "Stream has already been listened to".
            Card(
              key: const ValueKey('dettaglio_partita_squadra'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: StreamBuilder<int>(
                  key: ValueKey(_numeroRetryStream),
                  stream: _streamPostiDisponibili,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      final Object errore = snapshot.error!;
                      final String messaggio = errore is AppException
                          ? errore.message
                          : AppException.unexpected().message;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SQUADRA CONVOCATA'),
                          const SizedBox(height: 12),
                          _messaggioErroreRsvp(messaggio),
                          TextButton(
                            onPressed: _riprovaLetturaPosti,
                            child: const Text('Riprova'),
                          ),
                        ],
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final int postiDaStream = snapshot.data!;
                    // Il repository scarta i refresh avviati prima dell'esito
                    // RSVP: un conteggio diverso arriva da una lettura valida.
                    if (_ultimoNumeroPostiStream != postiDaStream) {
                      _ultimoNumeroPostiStream = postiDaStream;
                      _postiDisponibiliDaRsvp = null;
                      _statoPartitaDaRsvp = null;
                    }
                    final int postiDisponibili =
                        _postiDisponibiliDaRsvp ?? postiDaStream;
                    final bool partitaCompleta =
                        _statoPartitaDaRsvp == StatoPartita.completa ||
                        (_statoPartitaDaRsvp == null && postiDisponibili == 0);
                    _aggiornaQuotaSePartitaCompleta(postiDisponibili);
                    _pubblicaPostiCorrenti(postiDaStream);
                    final int partecipantiConfermati =
                        widget.numPartecipantiRichiesti - postiDisponibili;
                    final double avanzamento =
                        partecipantiConfermati /
                        widget.numPartecipantiRichiesti;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'SQUADRA CONVOCATA',
                              style: TextStyle(
                                color: ColoriKickly.testoSecondario,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '$partecipantiConfermati di '
                              '${widget.numPartecipantiRichiesti}',
                              style: const TextStyle(
                                color: ColoriKickly.testo,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LinearProgressIndicator(
                          value: avanzamento,
                          color: ColoriKickly.accento,
                          backgroundColor: ColoriKickly.bordo,
                        ),
                        // Completa e Annullata sono stati diversi dello
                        // statechart: per una partita annullata resta solo
                        // l'etichetta "Annullata" sotto il titolo.
                        if (!(_partitaAnnullata && postiDisponibili == 0)) ...[
                          const SizedBox(height: 12),
                          Text(
                            partitaCompleta
                                ? 'Completa'
                                : '$postiDisponibili posti liberi',
                            style: TextStyle(
                              color: partitaCompleta
                                  ? ColoriKickly.accento
                                  : ColoriKickly.testoSecondario,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
            if (_erroreRsvp != null) _messaggioErroreRsvp(_erroreRsvp!),
            if (_esitoRsvp != null) _messaggioConfermaRsvp(_esitoRsvp!),
            if (!_accettaRisposte && !_partitaAnnullata)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Le risposte sono chiuse: la partita non accetta più '
                  'conferme o ritiri.',
                  key: Key('dettaglio_partita_risposte_chiuse'),
                  style: TextStyle(color: ColoriKickly.testoSecondario),
                ),
              ),
            _buildPulsanteVotaMvp(context),
            _buildPulsantePagaQuota(context),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: ValueListenableBuilder<int?>(
            valueListenable: _postiCorrenti,
            builder: (BuildContext context, int? _, Widget? _) =>
                _buildPulsantiRsvp(context),
          ),
        ),
      ),
    );
  }

  /// Costruisce i pulsanti RSVP secondo lo stato della partita e la risposta
  /// del Giocatore (KCK-391, tabella degli stati approvata dal PM).
  ///
  /// - Partita Completa e Giocatore non iscritto: nessun pulsante, compare
  ///   "Partita al completo" (D8, TC_3.2_3).
  /// - Partita Completa e Giocatore confermato: solo «Non ci sono», perche'
  ///   il ritiro e' ammesso e riapre la partita (TC_3.2_6, statechart).
  /// - Dopo una prima risposta: «Vuoi cambiare la tua scelta?» senza dialog,
  ///   i pulsanti restano premibili (TC_3.2_1, TC_3.2_5).
  /// - Risposte chiuse o partita Annullata: pulsanti disattivati come prima.
  Widget _buildPulsantiRsvp(BuildContext context) {
    final bool alCompleto = _accettaRisposte && _partitaAlCompleto;
    final bool confermato = _rispostaGiocatore == RispostaStato.confermata;

    if (alCompleto && _iscrizioneLetta && !confermato) {
      return const Text(
        'Partita al completo',
        key: Key('dettaglio_partita_al_completo'),
        textAlign: TextAlign.center,
        style: TextStyle(
          color: ColoriKickly.testoSecondario,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    final bool rsvpDisattivato =
        _invioRsvpInCorso || _annullamentoInCorso || !_accettaRisposte;
    final bool mostraCiSono = !(alCompleto && confermato);
    final String? sceltaAttuale = !_accettaRisposte
        ? null
        : switch (_rispostaGiocatore) {
            RispostaStato.confermata => 'Hai confermato la tua presenza.',
            RispostaStato.ritirata => 'Hai detto che non ci sei.',
            _ => null,
          };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (sceltaAttuale != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              '$sceltaAttuale Vuoi cambiare la tua scelta?',
              key: const Key('dettaglio_partita_cambio_scelta'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: ColoriKickly.testoSecondario),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: rsvpDisattivato
                    ? null
                    : () => _inviaRisposta(conferma: false),
                child: _invioRsvpInCorso && _confermaInCorso == false
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : const Text('Non ci sono'),
              ),
            ),
            if (mostraCiSono) ...[
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: rsvpDisattivato
                      ? null
                      : () => _inviaRisposta(conferma: true),
                  child: _invioRsvpInCorso && _confermaInCorso == true
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                        )
                      : const Text('Ci sono'),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// Mostra l'azione MVP solo a un partecipante confermato di una partita conclusa.
  Widget _buildPulsanteVotaMvp(BuildContext context) {
    if (widget.partita?.stato != StatoPartita.conclusa) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<bool>(
      future: _partecipazioneConfermata,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _messaggioErroreAzione(snapshot.error!);
        }
        if (snapshot.data != true) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: OutlinedButton.icon(
            onPressed: () =>
                context.push('/partite/${widget.partita!.id}/voto-mvp'),
            icon: const Icon(Icons.star_outline),
            label: const Text("Vota l'MVP"),
          ),
        );
      },
    );
  }

  /// Mostra lo stato della quota del Giocatore e, se possibile, il pagamento.
  ///
  /// - quota `versata`: niente comando e indicazione «Quota già versata»
  ///   (TC_5.1_2, UC_PAG_1);
  /// - quota `da_versare` con `termineVersamento` passato: niente comando e
  ///   indicazione della scadenza (TC_5.1_3, UC_PAG_1 A3), anche prima che il
  ///   job del server annulli la partita (D6, ogni 5 minuti) e dopo
  ///   l'annullamento;
  /// - quota `da_versare` con termine valido: comando «Paga la quota», tranne
  ///   se la partita e' Annullata (anche da questa schermata,
  ///   [_partitaAnnullata]) o Conclusa, perche' in quegli stati non si deve
  ///   piu' proporre il versamento.
  Widget _buildPulsantePagaQuota(BuildContext context) {
    if (_quotaGiocatore == null) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<Quota?>(
      future: _quotaGiocatore,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _messaggioErroreAzione(snapshot.error!);
        }
        final quota = snapshot.data;
        final partita = widget.partita!;
        if (quota == null) {
          return const SizedBox.shrink();
        }
        if (quota.statoVersamento == StatoVersamento.versata &&
            !_partitaAnnullata) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text(
              'Quota già versata',
              key: Key('dettaglio_partita_quota_versata'),
              style: TextStyle(
                color: ColoriKickly.testoSecondario,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }
        if (quota.statoVersamento != StatoVersamento.daVersare ||
            partita.stato == StatoPartita.conclusa) {
          return const SizedBox.shrink();
        }
        if (DateTime.now().isAfter(quota.termineVersamento)) {
          final String scadenza = _formattaDataOra(quota.termineVersamento);
          final String conseguenza = _partitaAnnullata
              ? ''
              : ': la partita sarà annullata e le quote già versate saranno '
                    'rimborsate';
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Il termine per il versamento è scaduto il $scadenza$conseguenza.',
              key: const Key('dettaglio_partita_termine_scaduto'),
              style: const TextStyle(color: ColoriKickly.errore),
            ),
          );
        }
        if (_partitaAnnullata) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: FilledButton.icon(
            onPressed: () => _apriPagamento(context, quota, partita),
            icon: const Icon(Icons.payment),
            label: const Text('Paga la quota'),
          ),
        );
      },
    );
  }

  /// Apre il pagamento e rilegge la quota reale quando si torna al dettaglio.
  Future<void> _apriPagamento(
    BuildContext context,
    Quota quota,
    Partita partita,
  ) async {
    await context.push(
      '/pagamento/${quota.id}/${partita.id}',
      extra: {
        'titoloPartita': 'Calcetto ${_formattaTipologia(partita.tipologia)}',
        'nomeCampo': widget.campo?.nome ?? 'Campo',
        'costoCampo': widget.tariffaOraria ?? 0,
        'numPartecipanti': partita.numPartecipantiRichiesti,
      },
    );
    if (!mounted) return;

    setState(() {
      _quotaGiocatore = _leggiQuotaGiocatore();
    });
  }

  /// Converte un errore delle letture delle azioni in un messaggio applicativo.
  Widget _messaggioErroreAzione(Object errore) {
    final messaggio = errore is AppException
        ? errore.message
        : AppException.unexpected().message;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        messaggio,
        style: const TextStyle(color: ColoriKickly.errore),
      ),
    );
  }

  /// Evidenzia un messaggio di errore ricevuto dal Control o dallo stream.
  /// [key] distingue gli errori dell'annullamento da quelli RSVP.
  Widget _messaggioErroreRsvp(
    String messaggio, {
    Key key = const Key('dettaglio_partita_rsvp_errore'),
  }) {
    return Container(
      key: key,
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoriKickly.errore.withValues(alpha: 0.1),
        border: Border.all(color: ColoriKickly.errore.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        messaggio,
        style: const TextStyle(color: ColoriKickly.errore),
      ),
    );
  }

  /// Conferma l'esito RSVP senza interferire con gli aggiornamenti dello stream.
  /// [key] distingue l'esito dell'annullamento da quello RSVP.
  Widget _messaggioConfermaRsvp(
    String messaggio, {
    Key key = const Key('dettaglio_partita_rsvp_conferma'),
  }) {
    return Container(
      key: key,
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ColoriKickly.accento.withValues(alpha: 0.1),
        border: Border.all(color: ColoriKickly.accento.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        messaggio,
        style: const TextStyle(
          color: ColoriKickly.accento,
          fontWeight: FontWeight.w700,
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
