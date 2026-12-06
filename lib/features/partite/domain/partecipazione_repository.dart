import 'partecipazione.dart';

/// Esito RSVP restituito dal server con la disponibilità e lo stato correnti.
typedef EsitoRsvp = ({String esito, int? postiRimasti, String? statoPartita});

/// Contratto per le partecipazioni alle partite.
///
/// Il client non scrive mai la tabella `partecipazione`: conferma e ritiro
/// presenza sono decisi dalla Edge Function `rsvp` (DG3), che il repository
/// si limita a invocare con [registraRisposta] (KCK-248, strada A scelta dai PM).
abstract interface class PartecipazioneRepository {
  /// Cerca una partecipazione tramite la sua chiave.
  Future<Partecipazione?> findById(String id);

  /// Restituisce tutte le partecipazioni di una partita.
  Future<List<Partecipazione>> findByPartita(String partitaId);

  /// Restituisce tutte le partecipazioni di un Giocatore.
  Future<List<Partecipazione>> findByGiocatore(String giocatoreId);

  /// Restituisce la risposta univoca di un Giocatore per una partita.
  Future<Partecipazione?> findByGiocatoreEPartita(
    String giocatoreId,
    String partitaId,
  );

  /// Osserva in tempo reale le partecipazioni e i posti disponibili.
  ///
  /// Ogni emissione contiene lo stato corrente letto dalla tabella
  /// `partecipazione`; il canale non espone operazioni di scrittura RSVP.
  Stream<List<Partecipazione>> osservaPartecipazioni(String partitaId);

  /// Invia la risposta RSVP del Giocatore autenticato alla Edge Function `rsvp`.
  ///
  /// [risposta] e' `conferma` o `ritiro`. Il server serializza le richieste
  /// sulla partita (DG3) e restituisce il proprio esito: `confermata`,
  /// `ritirata`, `gia_confermata`, `partita_al_completo`,
  /// `partita_non_aperta` o `partita_non_trovata`, insieme a posti rimasti e
  /// stato corrente quando disponibili. Gli altri errori (rete, autenticazione)
  /// arrivano come AppException.
  Future<EsitoRsvp> registraRisposta(String partitaId, String risposta);
}
