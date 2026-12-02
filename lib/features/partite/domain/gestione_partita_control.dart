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
import '../../../core/errors/app_exception.dart';
import '../../strutture/domain/gestione_campi_control.dart';
import 'partita.dart';
import 'prenotazione.dart';
import 'prenotazione_control.dart';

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

/// Coordina creazione e riepilogo della partita (RF_PAR_1, UC_PAR_1).
///
/// L'id dell'Organizzatore lo passa la GUI, come in GestioneLegaControl: il
/// Control delle partite non dipende da Gestione Utenza.
class GestionePartitaControl {
  /// Crea il Control con PrenotazioneControl e GestioneCampiControl.
  ///
  /// [orologio] restituisce l'ora attuale; nei test si sostituisce per
  /// avere date prevedibili.
  GestionePartitaControl({
    required this.prenotazioneControl,
    required this.gestioneCampiControl,
    DateTime Function()? orologio,
  }) : _orologio = orologio ?? DateTime.now;

  /// Numero massimo di partecipanti di una partita (decisione F di KCK-313).
  static const numMassimoPartecipanti = 30;

  /// Verifica e prenota lo slot del campo (SD_UC_PAR_1).
  final PrenotazioneControl prenotazioneControl;

  /// Fornisce la tariffa del campo (D26).
  final GestioneCampiControl gestioneCampiControl;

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
    required String? campoId,
    required String? tipologia,
    required int? numPartecipantiRichiesti,
    required String privacy,
    String? legaId,
  }) async {
    final parametri = _validaParametri(
      dataOra: dataOra,
      campoId: campoId,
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
    required String? campoId,
    required String? tipologia,
    required int? numPartecipantiRichiesti,
    required String privacy,
    String? legaId,
    required String giocatoreId,
  }) async {
    final parametri = _validaParametri(
      dataOra: dataOra,
      campoId: campoId,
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
    required String? campoId,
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
    // TC_3.1_3: struttura sportiva non selezionata.
    if (campoId == null || campoId.trim().isEmpty) {
      throw ParametriPartitaNonValidiException(
        campo: ParametriPartitaNonValidiException.campoCampo,
        message: 'Seleziona un campo.',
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
      campoId: campoId,
      tipologia: tipologiaDb,
      numPartecipantiRichiesti: numero,
    );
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
}
