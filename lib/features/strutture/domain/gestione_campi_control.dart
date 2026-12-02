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
}
