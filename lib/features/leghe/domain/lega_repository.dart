import 'lega.dart';

/// Membro di una lega come lo mostra la card "Membri iscritti" (UI_LEG_3).
///
/// Contiene solo i dati minimi della lista: id del Giocatore, nome, cognome e
/// se e' amministratore della lega, nessun altro dato dell'Account (DG4,
/// KCK-276). E' un record e non una nuova classe del modello: raggruppa dati
/// di Lega e Giocatore gia' presenti nel class diagram.
typedef MembroLega = ({
  String idGiocatore,
  String nome,
  String cognome,
  bool amministratore,
});

/// Contratto di persistenza per leghe, membri e amministratori.
///
/// La generazione del codice invito e della relativa scadenza appartiene al
/// Control: il repository salva e recupera soltanto i valori dell'entity.
abstract interface class LegaRepository {
  /// Crea una lega e associa il giocatore creatore come membro e amministratore.
  Future<Lega> createLega(Lega lega, String adminGiocatoreId);

  /// Aggiorna i dati persistiti della lega.
  Future<Lega> updateLega(Lega lega);

  /// Cerca una lega tramite il suo identificativo.
  Future<Lega?> findById(String id);

  /// Cerca una lega tramite il codice invito già generato dal Control.
  Future<Lega?> findByCodiceInvito(String codiceInvito);

  /// Aggiunge il Giocatore alla lega identificata da un codice invito valido.
  ///
  /// [giocatoreId] identifica chi aderisce nelle implementazioni senza
  /// sessione; Supabase ricava l'identità dalla sessione autenticata.
  Future<Lega> uniscitiConCodice(String codiceInvito, String giocatoreId);

  /// Verifica l'unicità normalizzata del nome della lega.
  Future<bool> existsByNome(String nome);

  /// Restituisce le leghe di cui il giocatore è membro.
  Future<List<Lega>> findByGiocatore(String giocatoreId);

  /// Restituisce gli id dei Giocatori membri della lega.
  ///
  /// E' l'inverso di [findByGiocatore]: serve a GestioneLegaControl per
  /// mostrare la lista dei membri e per contare gli amministratori prima di
  /// una rimozione (RF_LEG_3, KCK-222). Una lega senza membri o inesistente
  /// restituisce una lista vuota.
  Future<List<String>> findMembri(String legaId);

  /// Restituisce i membri della lega con nome, cognome e ruolo, in un'unica
  /// lettura (KCK-276), ordinati per cognome e nome.
  ///
  /// Solo un membro della lega riceve la lista: per chi non e' membro, o per
  /// una lega inesistente, la lista e' vuota.
  Future<List<MembroLega>> findMembriConRuolo(String legaId);

  /// Restituisce tutte le leghe pubbliche.
  Future<List<Lega>> findPubbliche();

  /// Aggiunge un membro e, se richiesto, anche come amministratore.
  Future<void> aggiungiMembro(
    String legaId,
    String giocatoreId, {
    bool isAdmin = false,
  });

  /// Rimuove un membro rispettando il vincolo dell'ultimo amministratore.
  Future<void> rimuoviMembro(String legaId, String giocatoreId);

  /// Promuove un membro esistente ad amministratore.
  Future<void> promuoviAdAdmin(String legaId, String giocatoreId);

  /// Dice se il giocatore e' amministratore della lega.
  ///
  /// Serve ai Control per rifiutare le operazioni riservate agli
  /// amministratori (D13); lato server il controllo lo fa anche la RLS.
  Future<bool> isAmministratore(String legaId, String giocatoreId);
}
