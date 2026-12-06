import 'partita.dart';
import 'prenotazione.dart';

/// Contratto di persistenza per le prenotazioni degli slot dei campi.
///
/// Espone la ricerca degli slot occupati e la persistenza delle prenotazioni.
/// I vincoli sugli intervalli e la creazione atomica di partita e prenotazione
/// sono delegati al database.
abstract interface class PrenotazioneRepository {
  /// Cerca una prenotazione tramite la sua chiave.
  Future<Prenotazione?> findById(String id);

  /// Restituisce la prenotazione associata alla partita.
  Future<Prenotazione?> findByPartita(String partitaId);

  /// Restituisce le prenotazioni di un campo.
  Future<List<Prenotazione>> findByCampo(String campoId);

  /// Invoca `get_slot_occupati` e restituisce gli intervalli UTC nel formato
  /// `AAAA-MM-GGTHH:MM/AAAA-MM-GGTHH:MM` sovrapposti a `[inizio, fine)`.
  /// Include tutti gli slot `bloccato`, anche scaduti per coerenza con il
  /// vincolo `EXCLUDE` del database, e quelli `confermato`.
  Future<List<String>> findSlotOccupati(
    String campoId,
    DateTime inizio,
    DateTime fine,
  );

  /// Delega a `crea_partita` l'inserimento atomico di partita e prenotazione.
  /// I trigger del database calcolano importi e scadenza e creano la
  /// partecipazione confermata dell'organizzatore; restituisce le righe salvate
  /// con ID e valori calcolati. Segnala uno slot occupato con `AppException`
  /// avente `code: '23P01'` e gli errori di rete con `AppException.network`.
  Future<({Partita partita, Prenotazione prenotazione})> creaPartitaConSlot(
    Partita partita,
    Prenotazione prenotazione,
  );

  /// Crea una prenotazione per una partita e un campo.
  Future<Prenotazione> createPrenotazione(Prenotazione prenotazione);

  /// Aggiorna tutti i dati persistiti della prenotazione.
  Future<Prenotazione> updatePrenotazione(Prenotazione prenotazione);

  /// Aggiorna lo stato del blocco e la relativa scadenza.
  Future<Prenotazione> updateStatoBlocco(
    String id,
    String statoBlocco,
    DateTime? scadenzaBlocco,
  );

  /// Elimina una prenotazione tramite la sua chiave.
  Future<void> deletePrenotazione(String id);
}
