// Control GestioneCampiControl del sottosistema Strutture (KCK-313,
// decisione A dei PM).
//
// In SD_UC_PAR_1 i Control delle partite leggono disponibilita' e tariffa del
// Campo. Il Campo sta nel sottosistema Strutture: per rispettare la sola
// dipendenza ammessa Partite -> Strutture di component.puml, le letture
// passano da questo Control, che usa CampoRepository (D26, C16).
//
// Ordine delle chiamate: PrenotazioneControl.verificaSlot ->
// getDisponibilita -> CampoRepository.getDisponibilita;
// GestionePartitaControl.richiediRiepilogo -> getTariffa ->
// CampoRepository.getTariffa.
// Elenco dei campi (UC_PAR_1 passo 2, KCK-340, decisione dei PM; non c'e' un
// sequence diagram): FormCreazionePartita -> visualizzaCampi ->
// CampoRepository.findAll.
import '../../../core/errors/app_exception.dart';
import 'campo.dart';
import 'campo_repository.dart';

/// Dati del campo non validi nella configurazione del Gestore (RF_ACC_1,
/// UI_GES_3): il messaggio dice cosa correggere e [campo] accanto a quale
/// controllo mostrarlo.
class DatiCampoNonValidiException extends AppException {
  /// Crea l'errore per il controllo [campo] con il [message] per l'utente.
  DatiCampoNonValidiException({required this.campo, required super.message})
    : super(code: 'dati_campo_non_validi');

  /// Nome del campo del modulo.
  final String campo;

  /// Nome del campo di testo del nome.
  static const campoNome = 'nome';

  /// Nome del campo di testo dell'ubicazione.
  static const campoUbicazione = 'ubicazione';

  /// Nome del campo della tariffa oraria.
  static const campoTariffa = 'tariffa';

  /// Nome del gruppo giorni di apertura.
  static const campoGiorni = 'giorni';

  /// Nome del gruppo orari di apertura e chiusura.
  static const campoOrari = 'orari';

  /// Nome del gruppo di scelta della tipologia del campo (D33).
  static const campoTipologia = 'tipologia';
}

/// Il Gestore prova a modificare un campo che non e' suo (RF_ACC_1: il
/// Control verifica che l'utente sia il Gestore autorizzato).
class CampoNonDelGestoreException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  CampoNonDelGestoreException()
    : super(
        message: 'Puoi modificare solo i campi della tua struttura.',
        code: 'campo_non_del_gestore',
      );
}

/// Orari di apertura di un campo in forma strutturata: giorni da `lun` (1) a
/// `dom` (7) come `DateTime.weekday` e fascia in minuti dalla mezzanotte.
typedef OrariCampo = ({
  int giornoInizio,
  int giornoFine,
  int aperturaMinuti,
  int chiusuraMinuti,
});

/// Espone ai Control delle partite i dati del Campo che servono a creare una
/// partita (UC_PAR_1 passi 2 e 3).
///
/// Non verifica che l'utente sia un Gestore: i metodi li chiama
/// l'Organizzatore durante la creazione della partita (decisione A).
class GestioneCampiControl {
  /// Crea il Control con il repository dei campi.
  GestioneCampiControl({required this._campoRepository});

  final CampoRepository _campoRepository;

  /// Restituisce gli orari di disponibilita' del campo, o null se il campo
  /// non esiste.
  ///
  /// Delega a CampoRepository senza interpretare il testo: il formato lo
  /// legge PrenotazioneControl, che verifica lo slot. E' async perche' un errore
  /// del repository arrivi sempre come Future fallita.
  Future<String?> getDisponibilita(String campoId) async {
    return _campoRepository.getDisponibilita(campoId);
  }

  /// Restituisce la tariffa oraria del campo, o null se il campo non esiste.
  ///
  /// La usa GestionePartitaControl per calcolare la quota del riepilogo.
  Future<double?> getTariffa(String campoId) async {
    return _campoRepository.getTariffa(campoId);
  }

  /// Restituisce tutti i campi tra cui l'Organizzatore sceglie quello della
  /// partita (UC_PAR_1 passo 2), ordinati per nome.
  ///
  /// Metodo aggiunto dai PM su KCK-340: D22 e il class diagram non avevano
  /// un modo per elencare i campi, ma la GUI di creazione partita (KCK-314)
  /// ne ha bisogno. Come gli altri metodi non verifica il ruolo: il Campo e'
  /// leggibile da ogni utente autenticato. Gli errori di rete arrivano come
  /// AppException del repository.
  Future<List<Campo>> visualizzaCampi() async {
    return _campoRepository.findAll();
  }

  /// Valori ammessi per `Campo.tipologia` (formato di gioco, D33), dal 5v5
  /// all'11v11. Sono ripetuti qui perche' Strutture non puo' dipendere da
  /// Partite (component.puml) e quindi non importa `TipologiaPartita`.
  /// Devono restare uguali a `TipologiaPartita.valori` e alle CHECK
  /// `campo_tipologia_check`, `partita_tipologia_check` e
  /// `lega_tipologia_match_check`: se si aggiunge un formato, si aggiornano
  /// tutti insieme.
  static const List<String> tipologieCampo = [
    '5v5',
    '6v6',
    '7v7',
    '8v8',
    '9v9',
    '10v10',
    '11v11',
  ];

  /// Sigle dei giorni nell'ordine di `DateTime.weekday` (lun = 1 ... dom = 7).
  static const List<String> _giorni = [
    'lun',
    'mar',
    'mer',
    'gio',
    'ven',
    'sab',
    'dom',
  ];

  /// Formato di `Campo.orariDisponibilita` (decisione G di KCK-313): una sola
  /// fascia, es. "lun-dom 09:00-23:00", ore da 00 a 23.
  static final RegExp _formatoOrari = RegExp(
    r'^(lun|mar|mer|gio|ven|sab|dom)-(lun|mar|mer|gio|ven|sab|dom) '
    r'([01]\d|2[0-3]):([0-5]\d)-([01]\d|2[0-3]):([0-5]\d)$',
  );

  /// Restituisce i campi del Gestore [gestoreId] ordinati per nome
  /// (UI_GES_1 e UI_GES_2, RF_ACC_1). Gli errori di rete arrivano come
  /// AppException del repository.
  Future<List<Campo>> visualizzaCampiGestore(String gestoreId) async {
    final campi = await _campoRepository.findByGestoreCampo(gestoreId);
    return [...campi]..sort((a, b) => a.nome.compareTo(b.nome));
  }

  /// Compone `Campo.orariDisponibilita` da giorni e fascia scelti dal Gestore
  /// (UI_GES_3). Lancia [DatiCampoNonValidiException] se il primo giorno e'
  /// dopo l'ultimo (non si ammette il giro di settimana), se la fascia non e'
  /// tra 00:00 e 23:59 o se la chiusura non e' dopo l'apertura.
  String componiOrariDisponibilita(OrariCampo orari) {
    if (orari.giornoInizio < 1 ||
        orari.giornoFine > 7 ||
        orari.giornoInizio > orari.giornoFine) {
      throw DatiCampoNonValidiException(
        campo: DatiCampoNonValidiException.campoGiorni,
        message:
            'Scegli i giorni di apertura: il primo non puo\' '
            'essere dopo l\'ultimo.',
      );
    }
    const ultimoMinuto = 23 * 60 + 59;
    if (orari.aperturaMinuti < 0 ||
        orari.chiusuraMinuti > ultimoMinuto ||
        orari.aperturaMinuti >= orari.chiusuraMinuti) {
      throw DatiCampoNonValidiException(
        campo: DatiCampoNonValidiException.campoOrari,
        message: 'La chiusura deve essere dopo l\'apertura, entro le 23:59.',
      );
    }
    String hhmm(int minuti) =>
        '${(minuti ~/ 60).toString().padLeft(2, '0')}:'
        '${(minuti % 60).toString().padLeft(2, '0')}';
    return '${_giorni[orari.giornoInizio - 1]}-${_giorni[orari.giornoFine - 1]} '
        '${hhmm(orari.aperturaMinuti)}-${hhmm(orari.chiusuraMinuti)}';
  }

  /// Legge `Campo.orariDisponibilita` in forma strutturata per precompilare
  /// il modulo di modifica; null se il testo non e' nel formato ammesso.
  OrariCampo? interpretaOrariDisponibilita(String orariDisponibilita) {
    final match = _formatoOrari.firstMatch(orariDisponibilita.trim());
    if (match == null) return null;
    final primo = _giorni.indexOf(match.group(1)!) + 1;
    final ultimo = _giorni.indexOf(match.group(2)!) + 1;
    final apertura =
        int.parse(match.group(3)!) * 60 + int.parse(match.group(4)!);
    final chiusura =
        int.parse(match.group(5)!) * 60 + int.parse(match.group(6)!);
    if (primo > ultimo || apertura >= chiusura) return null;
    return (
      giornoInizio: primo,
      giornoFine: ultimo,
      aperturaMinuti: apertura,
      chiusuraMinuti: chiusura,
    );
  }

  /// Crea (se [campoId] e' null) o modifica un campo del Gestore [gestoreId]
  /// (RF_ACC_1, UI_GES_1 "Aggiungi un campo" e UI_GES_3) e restituisce il
  /// campo salvato, con l'id assegnato dal database.
  ///
  /// Valida nome e ubicazione non vuoti, tariffa maggiore di zero, tipologia
  /// tra [tipologieCampo] (obbligatoria, D33) e orari
  /// ([componiOrariDisponibilita]) e lancia [DatiCampoNonValidiException]
  /// senza scrivere niente. In modifica rilegge il campo e verifica che sia
  /// del Gestore ([CampoNonDelGestoreException]); la RLS lo garantisce
  /// comunque. Gli errori di rete arrivano come AppException.
  Future<Campo> salvaCampo({
    required String gestoreId,
    String? campoId,
    required String nome,
    required String ubicazione,
    required double? tariffaOraria,
    required OrariCampo orari,
    required String? tipologia,
  }) async {
    final nomePulito = nome.trim();
    if (nomePulito.isEmpty) {
      throw DatiCampoNonValidiException(
        campo: DatiCampoNonValidiException.campoNome,
        message: 'Inserisci il nome del campo.',
      );
    }
    final ubicazionePulita = ubicazione.trim();
    if (ubicazionePulita.isEmpty) {
      throw DatiCampoNonValidiException(
        campo: DatiCampoNonValidiException.campoUbicazione,
        message: "Inserisci l'indirizzo del campo.",
      );
    }
    if (tariffaOraria == null ||
        !tariffaOraria.isFinite ||
        tariffaOraria <= 0) {
      throw DatiCampoNonValidiException(
        campo: DatiCampoNonValidiException.campoTariffa,
        message: 'Inserisci una tariffa oraria maggiore di zero.',
      );
    }
    // La tipologia e' facoltativa nel database (campi precedenti a KCK-395)
    // ma obbligatoria quando il Gestore salva il campo (D33).
    if (tipologia == null || !tipologieCampo.contains(tipologia)) {
      throw DatiCampoNonValidiException(
        campo: DatiCampoNonValidiException.campoTipologia,
        message: 'Scegli il tipo di campo.',
      );
    }
    final orariDisponibilita = componiOrariDisponibilita(orari);
    // Arrotonda al centesimo, come la colonna numeric(10,2).
    final tariffa = (tariffaOraria * 100).roundToDouble() / 100;

    if (campoId == null) {
      return _campoRepository.createCampo(
        Campo(
          id: '',
          gestoreCampoId: gestoreId,
          nome: nomePulito,
          ubicazione: ubicazionePulita,
          tariffaOraria: tariffa,
          orariDisponibilita: orariDisponibilita,
          tipologia: tipologia,
        ),
      );
    }
    final esistente = await _campoRepository.findById(campoId);
    if (esistente == null || esistente.gestoreCampoId != gestoreId) {
      throw CampoNonDelGestoreException();
    }
    return _campoRepository.updateCampo(
      Campo(
        id: esistente.id,
        gestoreCampoId: gestoreId,
        nome: nomePulito,
        ubicazione: ubicazionePulita,
        tariffaOraria: tariffa,
        orariDisponibilita: orariDisponibilita,
        tipologia: tipologia,
      ),
    );
  }
}
