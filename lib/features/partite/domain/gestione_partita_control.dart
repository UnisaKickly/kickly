// Control GestionePartitaControl della tabella degli oggetti del RAD
// (UC_PAR_1): coordina la creazione della partita e il riepilogo dei costi.
//
// Ordine delle chiamate (SD_UC_PAR_1):
// FormCreazionePartita -> richiediRiepilogo -> validazione (D7) ->
// PrenotazioneControl.verificaSlot -> GestioneCampiControl.getTariffa (D26)
// -> calcolaQuota -> riepilogo alla GUI.
// FormCreazionePartita -> finalizzaCreazione -> PrenotazioneControl.prenotaSlot
// (una sola operazione atomica che crea Partita e Prenotazione, decisione C
// di KCK-313) -> esito alla GUI.
//
// La Partecipazione dell'Organizzatore e la commissione non le crea questo
// Control: le fanno i trigger del database (decisioni dei PM su KCK-313, D25).
//
// Annullamento (RF_PAR_3, statechart SCD_PAR_StatoPartita, D5, D6, KCK-321;
// non c'e' un sequence diagram):
// DettaglioPartita -> gestisciAnnullamento -> PartitaRepository.findById ->
// verificaAnnullamento (organizzatore, stato, limite di 24 ore) ->
// PartitaRepository.updateStato(Annullata) -> PrenotazioneControl.liberaSlot
// -> GestioneTransazioniControl.rimborsaQuote (solo da Completa o
// Confermata) -> esito alla GUI.
// La notifica di cancellazione agli iscritti non parte da qui: component.puml
// non ammette la dipendenza Partite -> Voto e Notifiche e le notifiche le
// crea il server (decisione su KCK-321, RF_NOT_1).
//
// Consultazione della dashboard partite (D4, KCK-367; non c'e' un sequence
// diagram): Dashboard -> visualizzaMiePartite / visualizzaPartitePubbliche ->
// PartitaRepository (+ PartecipazioneRepository) -> elenchi alla GUI.
// Dettaglio di una partita scelta dalla dashboard: Dashboard ->
// visualizzaDettaglioPartita -> PartitaRepository.findById ->
// PrenotazioneRepository.findByPartita -> GestioneCampiControl
// .visualizzaCampi -> partita, campo e importi alla GUI.
//
// Consultazione delle partite di una lega (RF_LEG_4, decisione dei PM su KCK-340; non c'e' un
// sequence diagram): DashboardLega -> GestioneLegaControl
// .visualizzaDashboardLega -> visualizzaPartiteLega ->
// PartitaRepository.findByLega -> prossime e storico alla GUI.
import '../../../core/errors/app_exception.dart';
import '../../pagamenti/domain/gestione_transazioni_control.dart';
import '../../strutture/domain/campo.dart';
import '../../strutture/domain/gestione_campi_control.dart';
import 'partita.dart';
import 'partecipazione.dart';
import 'partecipazione_repository.dart';
import 'partita_repository.dart';
import 'prenotazione.dart';
import 'prenotazione_control.dart';
import 'prenotazione_repository.dart';

/// Parametri della partita mancanti o non validi (DECISIONI_RAD D7).
///
/// Il sistema non crea la partita e non verifica lo slot; [campo] dice alla
/// GUI quale campo del form correggere (FormCreazionePartita).
class ParametriPartitaNonValidiException extends AppException {
  /// Crea l'errore per il campo del form indicato, con il messaggio da
  /// mostrare all'utente.
  ParametriPartitaNonValidiException({
    required this.campo,
    required super.message,
  }) : super(code: 'parametri_partita_non_validi');

  /// Campo "data e ora" del form.
  static const campoDataOra = 'dataOra';

  /// Campo "struttura sportiva" del form.
  static const campoCampo = 'campo';

  /// Campo "tipologia" del form.
  static const campoTipologia = 'tipologia';

  /// Campo "numero di partecipanti" del form.
  static const campoNumPartecipantiRichiesti = 'numPartecipantiRichiesti';

  /// Campo del form da correggere, uno dei valori `campo...` sopra.
  final String campo;
}

/// Richiesta di annullamento da un Giocatore che non e' l'Organizzatore della
/// partita (RF_PAR_3, scelta RU2 del Test Plan): la partita non cambia.
class AnnullamentoNonAutorizzatoException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  AnnullamentoNonAutorizzatoException()
    : super(
        message: "Solo l'organizzatore puo' annullare la partita.",
        code: 'annullamento_non_autorizzato',
      );
}

/// Partita in uno stato da cui lo statechart non ammette l'annullamento
/// (Annullata o Conclusa, scelta SA3 del Test Plan) o non piu' esistente: la
/// partita non cambia.
class PartitaNonAnnullabileException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  PartitaNonAnnullabileException()
    : super(
        message: "Impossibile annullare una partita gia' annullata o conclusa.",
        code: 'partita_non_annullabile',
      );
}

/// Richiesta di annullamento oltre il tempo limite di D5 (scelta TM2 del Test
/// Plan): la partita resta nel suo stato, lo slot resta prenotato e non parte
/// nessuna notifica.
class TempoLimiteAnnullamentoScadutoException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  TempoLimiteAnnullamentoScadutoException()
    : super(
        message:
            "Tempo limite per l'annullamento scaduto: la partita si puo' "
            "annullare fino a 24 ore prima dell'inizio.",
        code: 'tempo_limite_annullamento_scaduto',
      );
}

/// Partita, prenotazione o campo di una partita non piu' leggibili (per
/// esempio partita eliminata dopo che la dashboard l'ha elencata): la GUI non
/// puo' aprire il dettaglio e deve avvisare l'utente.
class DettaglioPartitaNonDisponibileException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  DettaglioPartitaNonDisponibileException()
    : super(
        message: "La partita non e' piu' disponibile. Aggiorna l'elenco.",
        code: 'dettaglio_partita_non_disponibile',
      );
}

/// Coordina creazione, riepilogo, annullamento e consultazione delle partite
/// (RF_PAR_1, UC_PAR_1, RF_PAR_3, D4).
///
/// L'id dell'Organizzatore lo passa la GUI, come in GestioneLegaControl: il
/// Control delle partite non dipende da Gestione Utenza.
class GestionePartitaControl {
  /// Crea il Control con PrenotazioneControl, GestioneCampiControl,
  /// PartitaRepository e GestioneTransazioniControl.
  ///
  /// [partecipazioneRepository] e [prenotazioneRepository] servono solo alle
  /// letture della dashboard (D4, KCK-367) e sono facoltativi per non
  /// cambiare i chiamanti che non le usano: chiamare quelle letture senza il
  /// repository relativo lancia uno [StateError].
  ///
  /// [orologio] restituisce l'ora attuale; nei test si sostituisce per
  /// avere date prevedibili.
  GestionePartitaControl({
    required this.prenotazioneControl,
    required this.gestioneCampiControl,
    required this.partitaRepository,
    required this.gestioneTransazioniControl,
    this.partecipazioneRepository,
    this.prenotazioneRepository,
    DateTime Function()? orologio,
  }) : _orologio = orologio ?? DateTime.now;

  /// Numero massimo di partecipanti di una partita (decisione F di KCK-313).
  static const numMassimoPartecipanti = 30;

  /// Verifica e prenota lo slot del campo (SD_UC_PAR_1).
  final PrenotazioneControl prenotazioneControl;

  /// Fornisce la tariffa del campo (D26).
  final GestioneCampiControl gestioneCampiControl;

  /// Legge la partita e ne aggiorna lo stato (annullamento, D6).
  final PartitaRepository partitaRepository;

  /// Rimborsa le quote versate di una partita annullata (RF_PAG_3, D6).
  final GestioneTransazioniControl gestioneTransazioniControl;

  /// Presenze del Giocatore, per "le mie partite" della dashboard (D4).
  final PartecipazioneRepository? partecipazioneRepository;

  /// Prenotazione di una partita, per il suo dettaglio dalla dashboard.
  final PrenotazioneRepository? prenotazioneRepository;

  /// Tempo limite per annullare: fino a 24 ore prima dell'inizio (D5). A 24
  /// ore esatte non si annulla piu', come nel trigger del database
  /// `verifica_cambio_stato_partita` (`data_ora - now() > 24 hours`).
  static const limiteAnnullamento = Duration(hours: 24);

  final DateTime Function() _orologio;

  /// Valida i parametri e restituisce il riepilogo con la quota individuale
  /// (UC_PAR_1 passi 1-3).
  ///
  /// I parametri del form possono essere vuoti (null): in quel caso, come per
  /// i valori non validi, lancia [ParametriPartitaNonValidiException] prima
  /// di qualsiasi chiamata ai repository (D7). Privacy e lega non si
  /// validano qui: il Test Plan non ha scelte di errore per la privacy e
  /// "pubblica senza lega" lo garantisce il CHECK del database (D24).
  Future<({double tariffaOraria, double quotaIndividuale})> richiediRiepilogo({
    required DateTime? dataOra,
    required Campo? campo,
    required String? tipologia,
    required int? numPartecipantiRichiesti,
    required String privacy,
    String? legaId,
  }) async {
    final parametri = _validaParametri(
      dataOra: dataOra,
      campo: campo,
      tipologia: tipologia,
      numPartecipantiRichiesti: numPartecipantiRichiesti,
    );
    await prenotazioneControl.verificaSlot(
      parametri.campoId,
      parametri.dataOra,
    );
    final tariffaOraria = await gestioneCampiControl.getTariffa(
      parametri.campoId,
    );
    if (tariffaOraria == null) {
      // Il campo e' stato rimosso dopo la verifica dello slot: struttura non
      // disponibile (UC_PAR_1 A1, scelta DC2), la stessa eccezione di
      // verificaSlot per un campo che non c'e' piu'.
      throw SlotNonDisponibileException(const []);
    }
    return (
      tariffaOraria: tariffaOraria,
      quotaIndividuale: calcolaQuota(
        tariffaOraria,
        parametri.numPartecipantiRichiesti,
      ),
    );
  }

  /// Crea la partita con stato "Aperta" e ne prenota lo slot (UC_PAR_1
  /// passi 4-5), dopo la conferma del riepilogo.
  ///
  /// Rivalida i parametri senza chiamare i repository (il tempo puo' essere
  /// passato dal riepilogo) e chiama PrenotazioneControl.prenotaSlot, che
  /// crea Partita e Prenotazione con una sola operazione atomica (decisione
  /// C). [giocatoreId] e' l'Organizzatore; la tipologia si salva nel formato
  /// del database ("5vs5" -> "5v5"). Restituisce le righe salvate, con id e
  /// importi assegnati dal database. Errori: quelli della validazione e di
  /// prenotaSlot (slot preso nel frattempo, rete).
  Future<({Partita partita, Prenotazione prenotazione})> finalizzaCreazione({
    required DateTime? dataOra,
    required Campo? campo,
    required String? tipologia,
    required int? numPartecipantiRichiesti,
    required String privacy,
    String? legaId,
    required String giocatoreId,
  }) async {
    final parametri = _validaParametri(
      dataOra: dataOra,
      campo: campo,
      tipologia: tipologia,
      numPartecipantiRichiesti: numPartecipantiRichiesti,
    );
    final partita = Partita(
      id: '',
      giocatoreId: giocatoreId,
      legaId: legaId,
      dataOra: parametri.dataOra,
      tipologia: parametri.tipologia,
      privacy: privacy,
      numPartecipantiRichiesti: parametri.numPartecipantiRichiesti,
      stato: StatoPartita.aperta,
    );
    return prenotazioneControl.prenotaSlot(partita, parametri.campoId);
  }

  /// Annulla la partita [partitaId] su richiesta del Giocatore [giocatoreId]
  /// (RF_PAR_3, azione gestisciAnnullamento() dello statechart, D6).
  ///
  /// Rilegge la partita per avere stato e data aggiornati, poi
  /// [verificaAnnullamento]: al primo errore lancia l'eccezione e non scrive
  /// niente. Se e' annullabile:
  /// 1. porta la partita ad Annullata (prima di liberare lo slot, perche' la
  ///    policy RLS libera solo lo slot di una partita gia' Annullata);
  /// 2. fa liberare lo slot da PrenotazioneControl;
  /// 3. se la partita era Completa o Confermata chiede il rimborso delle
  ///    quote versate a GestioneTransazioniControl (le quote nascono solo a
  ///    Completa, D25; scelta QV2 del Test Plan solo con PROPERTY_SA_PAG);
  ///    se il server non trova quote versate l'annullamento resta riuscito
  ///    ([NessunaQuotaVersataException] si ignora, TC_5.3_2).
  /// Gli errori dei repository (es. rete) si propagano alla GUI.
  Future<void> gestisciAnnullamento(
    String partitaId,
    String giocatoreId,
  ) async {
    final partita = await partitaRepository.findById(partitaId);
    if (partita == null) {
      throw PartitaNonAnnullabileException();
    }
    verificaAnnullamento(partita, giocatoreId);

    await partitaRepository.updateStato(partita.id, StatoPartita.annullata);
    await prenotazioneControl.liberaSlot(partita.id);
    if (partita.stato == StatoPartita.completa ||
        partita.stato == StatoPartita.confermata) {
      try {
        await gestioneTransazioniControl.rimborsaQuote(partita.id);
      } on NessunaQuotaVersataException {
        // Partita senza quote versate: l'annullamento e' riuscito e non
        // parte nessun rimborso (TC_5.3_2, KCK-323).
      } on RimborsoNonRiuscitoException {
        rethrow;
      } on AppException catch (errore, stackTrace) {
        // La partita e' gia' Annullata e lo slot e' libero: qualunque altro
        // errore del rimborso (codice sconosciuto, servizio non configurato)
        // e' per l'utente un "rimborso non riuscito" da ritentare, non un
        // annullamento fallito. Cosi' la GUI mostra la partita Annullata.
        throw RimborsoNonRiuscitoException(
          originalError: errore,
          stackTrace: stackTrace,
        );
      }
    }
  }

  /// Controlla se [giocatoreId] puo' annullare [partita] adesso, nell'ordine
  /// delle categorie del Test Plan (RF_PAR_3): organizzatore (RU), stato
  /// (SA, statechart) e tempo limite (TM, D5).
  ///
  /// Lancia [AnnullamentoNonAutorizzatoException],
  /// [PartitaNonAnnullabileException] o
  /// [TempoLimiteAnnullamentoScadutoException]; non accede ai repository.
  /// E' pubblico perche' anche DettaglioPartita deve sapere se mostrare il
  /// comando di annullamento senza ripetere la logica nella GUI.
  void verificaAnnullamento(Partita partita, String giocatoreId) {
    if (partita.giocatoreId != giocatoreId) {
      throw AnnullamentoNonAutorizzatoException();
    }
    final transizioni = StatoPartita.transizioniAmmesse[partita.stato];
    if (transizioni == null || !transizioni.contains(StatoPartita.annullata)) {
      throw PartitaNonAnnullabileException();
    }
    final mancano = partita.dataOra.difference(_orologio());
    if (mancano <= limiteAnnullamento) {
      throw TempoLimiteAnnullamentoScadutoException();
    }
  }

  /// Elenca le partite del Giocatore [idGiocatore] per "Le mie partite"
  /// della dashboard (D4, UI_6 e UI_PAR_1): quelle che ha organizzato e
  /// quelle in cui ha la presenza confermata.
  ///
  /// Unisce `PartitaRepository.findByGiocatore` e le partite delle sue
  /// partecipazioni confermate (lette una a una con `findById`), senza
  /// doppioni e in tutti gli stati, ordinate per [Partita.dataOra] crescente.
  /// La divisione tra "In programma" e "Disputate" la fa la schermata. Gli
  /// errori di rete arrivano come AppException del repository.
  Future<List<Partita>> visualizzaMiePartite(String idGiocatore) async {
    final PartecipazioneRepository? presenze = partecipazioneRepository;
    if (presenze == null) {
      throw StateError(
        'visualizzaMiePartite richiede il PartecipazioneRepository.',
      );
    }
    final Map<String, Partita> perId = {
      for (final Partita p in await partitaRepository.findByGiocatore(
        idGiocatore,
      ))
        p.id: p,
    };
    final List<Partecipazione> partecipazioni = await presenze.findByGiocatore(
      idGiocatore,
    );
    for (final Partecipazione partecipazione in partecipazioni) {
      if (partecipazione.rispostaStato != RispostaStato.confermata ||
          perId.containsKey(partecipazione.partitaId)) {
        continue;
      }
      final Partita? partita = await partitaRepository.findById(
        partecipazione.partitaId,
      );
      if (partita != null) perId[partita.id] = partita;
    }
    return perId.values.toList()
      ..sort((Partita a, Partita b) => a.dataOra.compareTo(b.dataOra));
  }

  /// Elenca le partite pubbliche con posti liberi per "Partite aperte
  /// vicino a te" della dashboard (D4, UI_6).
  ///
  /// `PartitaRepository.findPubbliche` esclude gia' le partite di lega; qui
  /// restano solo le Aperta (una partita Completa non ha posti liberi) non
  /// ancora iniziate secondo l'orologio del Control, ordinate per
  /// [Partita.dataOra] crescente. Gli errori di rete arrivano come
  /// AppException del repository.
  Future<List<Partita>> visualizzaPartitePubbliche() async {
    final DateTime adesso = _orologio();
    final List<Partita> partite = await partitaRepository.findPubbliche();
    return partite
        .where(
          (Partita p) =>
              p.stato == StatoPartita.aperta && p.dataOra.isAfter(adesso),
        )
        .toList()
      ..sort((Partita a, Partita b) => a.dataOra.compareTo(b.dataOra));
  }

  /// Rilegge la partita [partitaId] con il suo campo e gli importi, per
  /// aprire DettaglioPartita da una partita elencata dalla dashboard.
  ///
  /// Rilegge la partita (la dashboard puo' mostrare uno stato vecchio, per
  /// esempio dopo un annullamento), poi la Prenotazione e il Campo. Gli
  /// importi sono quelli assegnati dal database alla prenotazione (D26):
  /// [quotaIndividuale] e la tariffa oraria concordata, cioe' il costo
  /// concordato diviso la durata dello slot. Lancia
  /// [DettaglioPartitaNonDisponibileException] se la partita o il campo della
  /// prenotazione non esistono piu'; senza prenotazione restituisce campo e
  /// importi null (KCK-403); gli errori di rete arrivano come AppException
  /// del repository.
  Future<
    ({
      Partita partita,
      Campo? campo,
      double? tariffaOraria,
      double? quotaIndividuale,
    })
  >
  visualizzaDettaglioPartita(String partitaId) async {
    final PrenotazioneRepository? prenotazioni = prenotazioneRepository;
    if (prenotazioni == null) {
      throw StateError(
        'visualizzaDettaglioPartita richiede il PrenotazioneRepository.',
      );
    }
    final Partita? partita = await partitaRepository.findById(partitaId);
    if (partita == null) {
      throw DettaglioPartitaNonDisponibileException();
    }
    final Prenotazione? prenotazione = await prenotazioni.findByPartita(
      partitaId,
    );
    // Partita senza Prenotazione (dati incompleti, KCK-403): il dettaglio si
    // apre lo stesso, senza campo e importi, cosi' l'RSVP resta possibile.
    if (prenotazione == null) {
      return (
        partita: partita,
        campo: null,
        tariffaOraria: null,
        quotaIndividuale: null,
      );
    }
    final List<Campo> campi = await gestioneCampiControl.visualizzaCampi();
    final Campo? campo = campi
        .where((Campo c) => c.id == prenotazione.campoId)
        .firstOrNull;
    if (campo == null) {
      throw DettaglioPartitaNonDisponibileException();
    }
    return (
      partita: partita,
      campo: campo,
      tariffaOraria:
          prenotazione.costoConcordato / PrenotazioneControl.durataSlot.inHours,
      quotaIndividuale: prenotazione.quotaIndividuale,
    );
  }

  /// Quota individuale: tariffa oraria x durata dello slot, divisa per i
  /// partecipanti e arrotondata per eccesso al centesimo (D25, decisione D).
  ///
  /// Si calcola in centesimi interi per evitare errori di arrotondamento dei
  /// double (es. 70,00 / 12 = 5,84 e non 5,83). La commissione non c'entra:
  /// la calcola il trigger del database sulla Prenotazione.
  double calcolaQuota(double tariffaOraria, int numPartecipantiRichiesti) {
    if (numPartecipantiRichiesti <= 0) {
      throw ArgumentError.value(
        numPartecipantiRichiesti,
        'numPartecipantiRichiesti',
        'deve essere positivo',
      );
    }
    final costoCentesimi =
        (tariffaOraria * 100).round() * PrenotazioneControl.durataSlot.inHours;
    final quotaCentesimi =
        (costoCentesimi + numPartecipantiRichiesti - 1) ~/
        numPartecipantiRichiesti;
    return quotaCentesimi / 100;
  }

  /// Controlla i parametri obbligatori nell'ordine del form; al primo errore
  /// lancia [ParametriPartitaNonValidiException] con il campo da correggere.
  /// Restituisce i parametri validati, con la tipologia nel formato del
  /// database.
  ({
    DateTime dataOra,
    String campoId,
    String tipologia,
    int numPartecipantiRichiesti,
  })
  _validaParametri({
    required DateTime? dataOra,
    required Campo? campo,
    required String? tipologia,
    required int? numPartecipantiRichiesti,
  }) {
    // TC_3.1_2: data e ora mancanti.
    if (dataOra == null) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoDataOra,
        message: 'Data e ora della partita sono obbligatorie.',
      );
    }
    // TC_3.1_1: data e ora nel passato (D7).
    final adesso = _orologio();
    if (!dataOra.isAfter(adesso)) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoDataOra,
        message: 'Seleziona una data e un orario futuri validi.',
      );
    }
    // Scelta DT2 "troppo ravvicinata": anticipo minimo (decisione E).
    if (dataOra.isBefore(adesso.add(PrenotazioneControl.anticipoMinimo))) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoDataOra,
        message:
            'La partita va creata almeno '
            '${PrenotazioneControl.anticipoMinimo.inHours} ore prima '
            "dell'inizio.",
      );
    }
    // TC_3.1_5: tipologia non selezionata o non tra quelle ammesse.
    final tipologiaDb = _tipologiaPerDatabase(tipologia);
    if (tipologiaDb == null) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoTipologia,
        message: 'Seleziona una tipologia (es. 5vs5, 7vs7, 11vs11).',
      );
    }
    // TC_3.1_3: struttura sportiva non selezionata.
    if (campo == null || campo.id.trim().isEmpty) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoCampo,
        message: 'Seleziona un campo.',
      );
    }
    // Il campo deve avere una tipologia definita e identica a quella scelta.
    if (campo.tipologia == null || campo.tipologia != tipologiaDb) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoCampo,
        message:
            'Il campo selezionato non supporta la tipologia scelta. '
            'Seleziona un campo compatibile.',
      );
    }
    // TC_3.1_4: numero pari, almeno 2n della tipologia e al massimo 30
    // (D7, decisione F).
    final minimo = 2 * _giocatoriPerSquadra(tipologiaDb);
    final numero = numPartecipantiRichiesti;
    if (numero == null ||
        numero.isOdd ||
        numero < minimo ||
        numero > numMassimoPartecipanti) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti,
        message:
            'Il numero di partecipanti deve essere pari, tra $minimo e '
            '$numMassimoPartecipanti per il ${_tipologiaPerUtente(tipologiaDb)}.',
      );
    }
    return (
      dataOra: dataOra,
      campoId: campo.id,
      tipologia: tipologiaDb,
      numPartecipantiRichiesti: numero,
    );
  }

  /// Numero minimo di partecipanti richiesti per [tipologia] ("5vs5" o
  /// "5v5"): 2 volte i giocatori per squadra (D7), es. 10 per il 5vs5 e 14
  /// per il 7vs7. Restituisce null se la tipologia non e' ammessa.
  ///
  /// Serve a FormCreazionePartita per portare il contatore a un valore valido
  /// quando si cambia tipologia, senza ripetere la regola nella GUI.
  int? numMinimoPartecipanti(String? tipologia) {
    final tipologiaDb = _tipologiaPerDatabase(tipologia);
    return tipologiaDb == null ? null : 2 * _giocatoriPerSquadra(tipologiaDb);
  }

  /// Orari di inizio liberi del campo [campoId] nel giorno [giorno] (UC_PAR_1
  /// passo 2, "mostra disponibilita'" del RAD). Delega a
  /// [PrenotazioneControl.slotLiberi]; con campo nullo restituisce una lista
  /// vuota. Gli errori di rete arrivano come AppException del repository.
  Future<List<DateTime>> visualizzaSlotLiberi(
    String? campoId,
    DateTime giorno,
  ) async {
    if (campoId == null || campoId.trim().isEmpty) return const [];
    return prenotazioneControl.slotLiberi(campoId, giorno);
  }

  /// Prenotazioni dei campi del Gestore del Campo [gestoreCampoId], per la
  /// DashboardGestore (UI_GES_2 "Prossime prenotazioni", UI_GES_4
  /// "Prenotazioni e accrediti"; RAD: "consultare prenotazione e accrediti").
  ///
  /// Legge i campi del Gestore da GestioneCampiControl (dipendenza ammessa
  /// Partite -> Strutture) e per ciascuno le prenotazioni dal repository:
  /// la RLS di `prenotazione` le rende leggibili al Gestore del campo. Ogni
  /// elemento riporta anche inizio e fine dello slot, ricavati da
  /// `Prenotazione.intervallo` (UTC); le prenotazioni con intervallo non
  /// interpretabile si ignorano. Ordine: dalla piu' vicina nel tempo alla
  /// piu' lontana (inizio crescente).
  ///
  /// Non legge partita e quote: sono private dei giocatori e il Gestore non
  /// le vede (D30), quindi tipologia e quote versate non fanno parte del
  /// risultato.
  Future<
    List<
      ({Campo campo, Prenotazione prenotazione, DateTime inizio, DateTime fine})
    >
  >
  visualizzaPrenotazioniGestore(String gestoreCampoId) async {
    final PrenotazioneRepository? prenotazioni = prenotazioneRepository;
    if (prenotazioni == null) {
      throw StateError(
        'visualizzaPrenotazioniGestore richiede il PrenotazioneRepository.',
      );
    }
    final List<Campo> campi = await gestioneCampiControl.visualizzaCampiGestore(
      gestoreCampoId,
    );
    final risultato =
        <
          ({
            Campo campo,
            Prenotazione prenotazione,
            DateTime inizio,
            DateTime fine,
          })
        >[];
    for (final Campo campo in campi) {
      for (final Prenotazione p in await prenotazioni.findByCampo(campo.id)) {
        final List<String> parti = p.intervallo.split('/');
        final DateTime? inizio = parti.length == 2
            ? DateTime.tryParse('${parti[0]}Z')
            : null;
        final DateTime? fine = parti.length == 2
            ? DateTime.tryParse('${parti[1]}Z')
            : null;
        if (inizio == null || fine == null) continue;
        risultato.add((
          campo: campo,
          prenotazione: p,
          inizio: inizio,
          fine: fine,
        ));
      }
    }
    risultato.sort((a, b) => a.inizio.compareTo(b.inizio));
    return risultato;
  }

  /// Converte la tipologia della GUI ("5vs5", come nei casi d'uso) nel valore
  /// del database ("5v5", [TipologiaPartita]); accetta anche il valore del
  /// database. Restituisce null se la tipologia e' vuota o non ammessa.
  static String? _tipologiaPerDatabase(String? tipologia) {
    if (tipologia == null) return null;
    final valore = tipologia.trim().replaceFirst('vs', 'v');
    return TipologiaPartita.valori.contains(valore) ? valore : null;
  }

  /// Giocatori in campo per squadra di una tipologia del database (es. 5 per
  /// "5v5").
  static int _giocatoriPerSquadra(String tipologiaDb) {
    return int.parse(tipologiaDb.split('v').first);
  }

  /// Riporta la tipologia del database nel formato dei casi d'uso ("5vs5")
  /// per i messaggi all'utente.
  static String _tipologiaPerUtente(String tipologiaDb) {
    return tipologiaDb.replaceFirst('v', 'vs');
  }

  /// Restituisce le partite della lega [idLega] divise in prossime e storico
  /// (RF_LEG_4, consultazione assegnata a questo Control dai PM su KCK-340,
  /// come le altre consultazioni di partite di D4).
  ///
  /// Il filtro e' per stato, non per data (decisione dei PM su KCK-340):
  /// [prossime] sono le partite Aperta, Completa e Confermata in ordine di
  /// dataOra crescente; [storico] solo le Conclusa (gli incontri svolti,
  /// D17), dalla piu' recente. Le Annullata non compaiono: non si sono
  /// giocate. Non controlla l'appartenenza alla lega, perche' Partite non
  /// puo' dipendere da Leghe (component.puml): la verifica GestioneLegaControl
  /// prima di chiamarlo. Gli errori di rete arrivano come AppException del
  /// repository.
  Future<({List<Partita> prossime, List<Partita> storico})>
  visualizzaPartiteLega(String idLega) async {
    final List<Partita> partite = await partitaRepository.findByLega(idLega);
    const statiProssime = {
      StatoPartita.aperta,
      StatoPartita.completa,
      StatoPartita.confermata,
    };
    final List<Partita> prossime =
        partite.where((Partita p) => statiProssime.contains(p.stato)).toList()
          ..sort((Partita a, Partita b) => a.dataOra.compareTo(b.dataOra));
    final List<Partita> storico =
        partite.where((Partita p) => p.stato == StatoPartita.conclusa).toList()
          ..sort((Partita a, Partita b) => b.dataOra.compareTo(a.dataOra));
    return (prossime: prossime, storico: storico);
  }
}
