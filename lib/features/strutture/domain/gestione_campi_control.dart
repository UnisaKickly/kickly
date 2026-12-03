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
import 'campo.dart';
import 'campo_repository.dart';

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
}
