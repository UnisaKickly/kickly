// Control GestioneLegaControl della tabella degli oggetti del RAD
// (§3.4.4.1.2): realizza UC_LEG_1 passi 1-4 (RF_LEG_1), cioe' validazione,
// controllo dei nomi duplicati, registrazione della lega e nomina
// dell'Amministratore, ed e' esteso alla modifica dei dettagli della lega
// (RF_LEG_1) e alla gestione di membri e amministratori (RF_LEG_3).
//
// Per questo flusso non c'e' un sequence diagram; l'ordine delle chiamate e':
// FormLega -> GestioneLegaControl.creaLega() -> LegaRepository.existsByNome()
// -> LegaRepository.findByCodiceInvito() -> LegaRepository.createLega() ->
// DashboardLega. Se createLega rifiuta un duplicato, il Control richiama
// existsByNome() per capire se il duplicato e' il nome o il codice d'invito.
// Modifica: FormLega -> GestioneLegaControl.modificaDettagliLega() ->
// LegaRepository.findById() -> LegaRepository.isAmministratore() ->
// LegaRepository.existsByNome() (solo se il nome cambia) ->
// LegaRepository.updateLega() -> DashboardLega.
// Elenco (VistaLeghe, KCK-249): VistaLeghe ->
// GestioneLegaControl.visualizzaLeghe() -> LegaRepository.findByGiocatore()
// -> LegaRepository.isAmministratore() per ogni lega.
// Gestione membri (RF_LEG_3, KCK-222), dalla DashboardLega:
// lista: visualizzaMembri() -> findById() -> findMembriConRuolo();
// promozione: promuoviAdAmministratore() -> findById() -> isAmministratore()
// -> findMembriConRuolo() -> promuoviAdAdmin();
// rimozione: rimuoviMembro() -> findById() -> isAmministratore() ->
// findMembriConRuolo() (anche per contare gli amministratori) ->
// LegaRepository.rimuoviMembro().
// findMembriConRuolo legge nome, cognome e ruolo con un'unica query
// (funzione SQL membri_lega, KCK-276).
// Dashboard (RF_LEG_4, KCK-340; non c'e' un sequence diagram): DashboardLega
// -> visualizzaDashboardLega() -> findById() -> findMembriConRuolo() ->
// controllo dell'appartenenza (D17) ->
// GestionePartitaControl.visualizzaPartiteLega() (component.puml ammette
// solo Leghe -> Control di Partite, non PartitaRepository) -> riepilogo alla
// GUI. Le statistiche di gol e assist della lega sono rinviate a KCK-351
// (decisione dei PM su KCK-340).
// La validazione dei dati sta qui, non nella GUI ne' nel repository (ticket
// KCK-242). Nessun import di Flutter o di SDK esterni (DG9).
import 'dart:math';

import '../../../core/errors/app_exception.dart';
import '../../partite/domain/gestione_partita_control.dart';
import '../../partite/domain/partita.dart';
import 'gestione_adesione_control.dart';
import 'lega.dart';
import 'lega_repository.dart';

/// Indirizzo base condiviso dei link d'invito alle leghe.
///
/// Mantiene un unico punto di configurazione per il canale web degli inviti,
/// cosi' i Control non dipendono da una configurazione duplicata.
const indirizzoBaseInvito = 'https://unisakickly.github.io/kickly/';

/// Dati del modulo di creazione non validi (UC_LEG_1 E1, "dati non validi").
///
/// [campo] dice alla GUI quale campo evidenziare, come chiede E1.
class DatiLegaNonValidiException extends AppException {
  /// Crea l'errore per il campo indicato: [nome], [tipologiaMatch] o
  /// [privacy].
  ///
  /// [messaggio] sostituisce il messaggio predefinito del campo quando lo
  /// stesso campo puo' essere sbagliato in piu' modi (es. nome troppo lungo).
  DatiLegaNonValidiException(this.campo, {String? messaggio})
    : super(
        message: messaggio ?? _messaggioPer(campo),
        code: 'dati_lega_non_validi',
      );

  /// Nome del campo nome della lega.
  static const nome = 'nome';

  /// Nome del campo tipologia di match.
  static const tipologiaMatch = 'tipologiaMatch';

  /// Nome del campo livello di privacy.
  static const privacy = 'privacy';

  /// Campo da correggere: [nome], [tipologiaMatch] o [privacy].
  final String campo;

  /// Sceglie il messaggio per l'utente in base al campo da correggere.
  static String _messaggioPer(String campo) {
    switch (campo) {
      case nome:
        // Oracolo di TC_2.1_1 e TC_2.1_8: il messaggio per il nome vuoto deve
        // citare i limiti ammessi (da 1 a 30 caratteri).
        return 'Il nome della lega deve contenere tra 1 e '
            '${GestioneLegaControl.lunghezzaMassimaNome} caratteri';
      case tipologiaMatch:
        return 'Scegli una tipologia di match valida';
      default:
        return 'Scegli se la lega e\' Pubblica o Privata';
    }
  }
}

/// Nome della lega gia' usato da un'altra lega (UC_LEG_1 E1, D21).
///
/// Il confronto non distingue maiuscole e spazi iniziali/finali (D21).
class NomeLegaGiaInUsoException extends AppException {
  /// Crea l'errore con il messaggio di E1.
  NomeLegaGiaInUsoException({super.originalError, super.stackTrace})
    : super(
        // Oracolo di TC_2.1_2 e TC_2.1_9: il messaggio invita a scegliere un
        // nome univoco; resta il testo di E1 «Nome lega gia' in uso».
        message: 'Nome lega gia\' in uso: scegli un nome univoco',
        code: 'nome_lega_in_uso',
      );

  /// Campo del modulo da evidenziare (sempre il nome).
  String get campo => DatiLegaNonValidiException.nome;
}

/// Operazione riservata agli amministratori chiesta da chi non lo e' (D13).
///
/// La GUI non mostra il comando a chi non e' amministratore; questo errore
/// copre una richiesta arrivata comunque (TF_LEG_07).
class OperazioneNonPermessaException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  OperazioneNonPermessaException()
    : super(
        message: 'Solo un amministratore puo\' modificare la lega',
        code: 'operazione_non_permessa',
      );
}

/// Invito condiviso da chi non ha il ruolo di amministratore della lega.
///
/// Protegge il canale di condivisione su richieste dirette (TF_LEG_11):
/// la GUI puo' nascondere il comando, ma il Control rifiuta ugualmente.
class CondivisioneInvitoNonPermessaException extends AppException {
  /// Crea l'errore con il messaggio leggibile per l'utente.
  CondivisioneInvitoNonPermessaException()
    : super(
        message: 'Solo un amministratore puo\' condividere l\'invito',
        code: 'condivisione_invito_non_permessa',
      );
}

/// Gestione dei membri chiesta da chi non e' amministratore (D13, RF_LEG_3).
///
/// La GUI non mostra i comandi di promozione e rimozione al membro ordinario;
/// questo errore copre una richiesta arrivata comunque (TF_LEG_23).
class GestioneMembriNonPermessaException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  ///
  /// [messaggio] sostituisce quello predefinito quando a chiedere la lista dei
  /// membri e' chi non e' nemmeno membro della lega.
  GestioneMembriNonPermessaException({String? messaggio})
    : super(
        message:
            messaggio ??
            'Solo un amministratore puo\' gestire i membri della lega',
        code: 'gestione_membri_non_permessa',
      );
}

/// Rimozione dell'unico amministratore della lega (D17, TF_LEG_22).
///
/// Il class diagram chiede almeno un amministratore per lega (1..*): prima
/// di uscire l'amministratore deve nominarne un altro.
class UnicoAmministratoreException extends AppException {
  /// Crea l'errore con il messaggio deciso in D17.
  UnicoAmministratoreException({super.originalError, super.stackTrace})
    : super(
        message: 'Nomina un altro amministratore prima di uscire',
        code: 'unico_amministratore',
      );
}

/// Il Giocatore su cui agire non e' membro della lega (RF_LEG_3).
///
/// Si puo' promuovere o rimuovere solo chi e' nella lista dei membri.
class MembroNonTrovatoException extends AppException {
  /// Crea l'errore con il messaggio per l'utente.
  MembroNonTrovatoException()
    : super(
        message: 'Il giocatore non e\' membro della lega',
        code: 'membro_non_trovato',
      );
}

/// Dashboard della lega aperta da chi non ne e' membro (D17, RF_LEG_4).
///
/// Un non membro non vede la DashboardLega. [legaPubblica] dice alla GUI
/// cosa mostrare: per una lega pubblica il comando per unirsi (UC_LEG_1 A1),
/// per una privata il messaggio di D17. Di norma la RLS nasconde gia' le
/// leghe private ai non membri (che ricevono [LegaNonTrovataException]):
/// il caso privato resta per coerenza con D17.
class DashboardLegaNonVisibileException extends AppException {
  /// Crea l'errore con il messaggio adatto alla privacy della lega.
  DashboardLegaNonVisibileException({required this.legaPubblica})
    : super(
        message: legaPubblica
            ? 'Unisciti alla lega per vederne la dashboard'
            : 'Lega privata: serve un invito',
        code: 'dashboard_lega_non_visibile',
      );

  /// Vero se la lega e' pubblica: la GUI mostra il comando per unirsi.
  final bool legaPubblica;
}

/// Gestisce creazione, modifica, membri e dashboard di una lega (UC_LEG_1
/// passi 1-4, RF_LEG_1, RF_LEG_3, RF_LEG_4).
///
/// Legge e scrive i dati delle leghe tramite LegaRepository; le partite
/// della lega le chiede a GestionePartitaControl (component.puml:
/// LegheControl ..> PartiteControl). L'id del Giocatore lo
/// passa la GUI: nel component diagram dell'SDD il Control delle leghe non
/// dipende da Gestione Utenza.
class GestioneLegaControl {
  /// Crea il Control con il repository delle leghe e il Control delle
  /// partite, che fornisce prossime partite e storico alla dashboard
  /// (RF_LEG_4). E' obbligatorio: un cablaggio dimenticato deve fallire in
  /// compilazione, non a runtime sulla dashboard (decisione dei PM, KCK-340).
  ///
  /// [orologio] restituisce l'ora attuale; si puo' sostituire nei test per
  /// avere una scadenza del codice d'invito prevedibile.
  GestioneLegaControl({
    required this._legaRepository,
    required this._gestionePartitaControl,
    DateTime Function()? orologio,
  }) : _orologio = orologio ?? DateTime.now;

  /// Durata del codice d'invito generato alla creazione.
  ///
  /// Il RAD non dice la durata: 7 giorni dalla creazione (D29).
  static const durataCodiceInvito = Duration(days: 7);

  /// Lunghezza massima del nome della lega, in caratteri.
  ///
  /// Il limite e' nel mock-up UI_LEG_2 ("Massimo 30 caratteri"), che fa parte
  /// del RAD (§3.4.6); richiesto dai PM nel commento 11246 di KCK-249. Vale in
  /// creazione e in modifica; FormLega lo usa anche come `maxLength`.
  static const lunghezzaMassimaNome = 30;

  /// Lunghezza del codice d'invito (D29).
  static const lunghezzaCodiceInvito = 8;

  /// Caratteri del codice d'invito: lettere maiuscole e cifre senza quelli
  /// facili da confondere (0/O, 1/I), perche' il codice si digita a mano
  /// (UC_LEG_1 passo 6).
  static const _caratteriCodice = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  /// Tentativi massimi per trovare un codice non ancora usato.
  static const _tentativiCodice = 5;

  /// Codice PostgreSQL di violazione di unicita' (nome o codice duplicato).
  static const _codiceDuplicato = '23505';

  /// Codice PostgreSQL con cui il trigger di integrita' rifiuta la rimozione
  /// dell'ultimo amministratore (migration A).
  static const _codiceUltimoAmministratore = '23514';

  final LegaRepository _legaRepository;
  final GestionePartitaControl _gestionePartitaControl;
  final DateTime Function() _orologio;
  final Random _casuale = Random.secure();

  /// Registra una nuova lega e ne nomina amministratore chi la crea.
  ///
  /// [tipologiaMatch] e [privacy] sono nulli se non selezionati; quando
  /// presenti, devono appartenere rispettivamente a [TipologiaMatch] e
  /// [PrivacyLega]. Restituisce la lega salvata, con il codice d'invito
  /// univoco e la sua scadenza, che la GUI mostra nella DashboardLega
  /// (passo 4). Una lega pubblica (A1) e' visibile nella ricerca globale
  /// tramite LegaRepository.findPubbliche().
  /// Lancia [DatiLegaNonValidiException] se un dato non e' valido e
  /// [NomeLegaGiaInUsoException] se il nome e' gia' usato (E1); gli altri
  /// errori (es. rete) arrivano come AppException del repository.
  Future<Lega> creaLega({
    required String nome,
    required String? tipologiaMatch,
    required String? privacy,
    required String idGiocatore,
  }) async {
    final String nomePulito = nome.trim();
    final ({String tipologiaMatch, String privacy}) datiValidi = _validaDati(
      nomePulito,
      tipologiaMatch,
      privacy,
    );

    if (await _legaRepository.existsByNome(nomePulito)) {
      throw NomeLegaGiaInUsoException();
    }

    // Si riprova se il database rifiuta il codice d'invito perche' gia' usato
    // da una lega creata nel frattempo (passo 4: codice "univoco").
    for (var tentativo = 1; ; tentativo++) {
      final String codiceInvito = await _generaCodiceInvito();
      // L'id lo genera il database (D23): la stringa vuota indica una lega
      // non ancora salvata.
      final Lega nuovaLega = Lega(
        id: '',
        nome: nomePulito,
        tipologiaMatch: datiValidi.tipologiaMatch,
        privacy: datiValidi.privacy,
        codiceInvito: codiceInvito,
        scadenzaCodiceInvito: _orologio().add(durataCodiceInvito),
      );

      try {
        // Lega, membro e amministratore in un'unica transazione (D23).
        return await _legaRepository.createLega(nuovaLega, idGiocatore);
      } on AppException catch (error, stackTrace) {
        if (error.code != _codiceDuplicato) {
          rethrow;
        }
        // Due creazioni contemporanee con lo stesso nome: il controllo
        // precedente passa per entrambe, ma l'indice UNIQUE del database ne
        // rifiuta una (D21).
        if (await _legaRepository.existsByNome(nomePulito)) {
          throw NomeLegaGiaInUsoException(
            originalError: error,
            stackTrace: stackTrace,
          );
        }
        // Altrimenti il duplicato e' il codice d'invito: se ne genera un altro.
        if (tentativo >= _tentativiCodice) {
          rethrow;
        }
      }
    }
  }

  /// Aggiorna nome, tipologia e privacy di una lega esistente (RF_LEG_1).
  ///
  /// Solo un amministratore della lega puo' modificarla (D13). Il nome deve
  /// restare unico come in creazione (D17, D21): tenere lo stesso nome, anche
  /// cambiando solo maiuscole o spazi, e' permesso. Codice d'invito e
  /// scadenza restano invariati. Restituisce la lega aggiornata, che la GUI
  /// mostra nella DashboardLega.
  /// Lancia [DatiLegaNonValidiException], [NomeLegaGiaInUsoException] o
  /// [OperazioneNonPermessaException]; se la lega non esiste lancia
  /// un'AppException.
  Future<Lega> modificaDettagliLega({
    required String idLega,
    required String nome,
    required String? tipologiaMatch,
    required String? privacy,
    required String idGiocatore,
  }) async {
    final String nomePulito = nome.trim();
    final ({String tipologiaMatch, String privacy}) datiValidi = _validaDati(
      nomePulito,
      tipologiaMatch,
      privacy,
    );

    final Lega? legaAttuale = await _legaRepository.findById(idLega);
    if (legaAttuale == null) {
      throw AppException.database(
        message: 'Lega non trovata',
        code: 'lega_non_trovata',
      );
    }
    if (!await _legaRepository.isAmministratore(idLega, idGiocatore)) {
      throw OperazioneNonPermessaException();
    }

    // Il proprio nome non conta come duplicato: existsByNome lo troverebbe.
    final bool nomeCambiato =
        _normalizzaNome(nomePulito) != _normalizzaNome(legaAttuale.nome);
    if (nomeCambiato && await _legaRepository.existsByNome(nomePulito)) {
      throw NomeLegaGiaInUsoException();
    }

    final Lega legaModificata = Lega(
      id: legaAttuale.id,
      nome: nomePulito,
      tipologiaMatch: datiValidi.tipologiaMatch,
      privacy: datiValidi.privacy,
      codiceInvito: legaAttuale.codiceInvito,
      scadenzaCodiceInvito: legaAttuale.scadenzaCodiceInvito,
    );
    try {
      return await _legaRepository.updateLega(legaModificata);
    } on AppException catch (error, stackTrace) {
      // Un'altra lega ha preso lo stesso nome nel frattempo (indice UNIQUE).
      if (error.code == _codiceDuplicato) {
        throw NomeLegaGiaInUsoException(
          originalError: error,
          stackTrace: stackTrace,
        );
      }
      rethrow;
    }
  }

  /// Genera o restituisce il codice d'invito valido di una lega.
  ///
  /// Solo l'amministratore puo' gestire la condivisione. Il metodo recupera
  /// la lega, riusa un codice non scaduto e ne crea uno nuovo tramite il
  /// generatore univoco quando il codice manca o e' scaduto. Se il database
  /// rifiuta il nuovo codice per collisione con un invito gia' usato (23505),
  /// riprova fino al limite previsto da D29 con un altro codice generato;
  /// al superamento del limite restituisce l'errore del repository.
  Future<String> generaCodiceInvito({
    required String idLega,
    required String idGiocatore,
  }) async {
    if (!await _legaRepository.isAmministratore(idLega, idGiocatore)) {
      throw CondivisioneInvitoNonPermessaException();
    }

    final Lega? lega = await _legaRepository.findById(idLega);
    if (lega == null) {
      throw LegaNonTrovataException();
    }

    final String? codiceEsistente = lega.codiceInvito;
    final DateTime? scadenzaEsistente = lega.scadenzaCodiceInvito;
    final bool codiceValido =
        codiceEsistente != null &&
        codiceEsistente.isNotEmpty &&
        scadenzaEsistente != null &&
        _orologio().isBefore(scadenzaEsistente);
    if (codiceValido) {
      return codiceEsistente;
    }

    for (var tentativo = 1; tentativo <= _tentativiCodice; tentativo++) {
      final String nuovoCodice = await _generaCodiceInvito();
      final Lega legaAggiornata = Lega(
        id: lega.id,
        nome: lega.nome,
        tipologiaMatch: lega.tipologiaMatch,
        privacy: lega.privacy,
        codiceInvito: nuovoCodice,
        scadenzaCodiceInvito: _orologio().add(durataCodiceInvito),
      );
      try {
        await _legaRepository.updateLega(legaAggiornata);
        return nuovoCodice;
      } on AppException catch (error) {
        if (error.code != _codiceDuplicato) {
          rethrow;
        }
        if (tentativo >= _tentativiCodice) {
          rethrow;
        }
      }
    }
    throw AppException.unexpected(
      originalError: StateError('Nessun codice d\'invito libero trovato.'),
    );
  }

  /// Sostituisce il codice d'invito della lega con uno nuovo valido per sette
  /// giorni; solo un amministratore puo' richiedere la rigenerazione (D32).
  Future<Lega> rigeneraCodiceInvito(String idLega, String idGiocatore) async {
    if (!await _legaRepository.isAmministratore(idLega, idGiocatore)) {
      throw CondivisioneInvitoNonPermessaException();
    }

    final Lega? lega = await _legaRepository.findById(idLega);
    if (lega == null) {
      throw LegaNonTrovataException();
    }

    for (var tentativo = 1; tentativo <= _tentativiCodice; tentativo++) {
      final String nuovoCodice = await _generaCodiceInvito();
      final Lega legaAggiornata = Lega(
        id: lega.id,
        nome: lega.nome,
        tipologiaMatch: lega.tipologiaMatch,
        privacy: lega.privacy,
        codiceInvito: nuovoCodice,
        scadenzaCodiceInvito: _orologio().add(durataCodiceInvito),
      );
      try {
        return await _legaRepository.updateLega(legaAggiornata);
      } on AppException catch (error) {
        if (error.code != _codiceDuplicato || tentativo >= _tentativiCodice) {
          rethrow;
        }
      }
    }
    throw AppException.unexpected(
      originalError: StateError('Nessun codice d\'invito libero trovato.'),
    );
  }

  /// Genera il link d'invito valido per una lega amministrata dal Giocatore.
  ///
  /// Riutilizza [generaCodiceInvito] per preservare autorizzazione, scadenza
  /// e rigenerazione del codice, e costruisce il nuovo canale web come link
  /// senza modificare router o gestione dei membri.
  Future<String> generaLinkInvito({
    required String idLega,
    required String idGiocatore,
  }) async {
    final String codice = await generaCodiceInvito(
      idLega: idLega,
      idGiocatore: idGiocatore,
    );
    return '$indirizzoBaseInvito#/lega/invito/$codice';
  }

  /// Restituisce le leghe di cui il Giocatore e' membro, ciascuna con il suo
  /// ruolo (VistaLeghe, UI_LEG_1: badge ADMIN o MEMBRO).
  ///
  /// [amministratore] e' true se il Giocatore e' amministratore della lega
  /// (D13): la GUI lo usa solo per il badge, i permessi li ricontrolla il
  /// Control a ogni operazione riservata. Gli errori (es. rete) arrivano come
  /// AppException del repository.
  Future<List<({Lega lega, bool amministratore})>> visualizzaLeghe(
    String idGiocatore,
  ) async {
    final List<Lega> leghe = await _legaRepository.findByGiocatore(idGiocatore);
    final List<bool> ruoli = await Future.wait(
      leghe.map(
        (Lega lega) => _legaRepository.isAmministratore(lega.id, idGiocatore),
      ),
    );
    return [
      for (var i = 0; i < leghe.length; i++)
        (lega: leghe[i], amministratore: ruoli[i]),
    ];
  }

  /// Restituisce i membri della lega con nome, cognome e ruolo (RF_LEG_3).
  ///
  /// La lista la vede ogni membro della lega, perche' anche la DashboardLega
  /// dei membri mostra i partecipanti (RF_LEG_4, mock-up UI_LEG_3); chi non e'
  /// membro non vede la lega (D17) e riceve [GestioneMembriNonPermessaException].
  /// Nome e cognome servono alla card "Membri iscritti" di UI_LEG_3;
  /// [MembroLega.amministratore] al badge ADMIN e ai comandi riservati agli
  /// amministratori (D13). I dati arrivano con un'unica lettura del
  /// repository (KCK-276).
  /// Lancia [LegaNonTrovataException] se la lega non esiste.
  Future<List<MembroLega>> visualizzaMembri({
    required String idLega,
    required String idGiocatore,
  }) async {
    await _trovaLega(idLega);
    final List<MembroLega> membri = await _legaRepository.findMembriConRuolo(
      idLega,
    );
    if (!membri.any((MembroLega m) => m.idGiocatore == idGiocatore)) {
      throw GestioneMembriNonPermessaException(
        messaggio: 'Solo i membri della lega ne vedono la lista dei membri',
      );
    }
    return membri;
  }

  /// Promuove un membro della lega ad amministratore (RF_LEG_3, TF_LEG_20).
  ///
  /// [idMembro] e' il Giocatore da promuovere, [idGiocatore] chi esegue
  /// l'operazione. Il membro resta tra i membri. Promuovere chi e' gia'
  /// amministratore non cambia nulla e non e' un errore.
  /// Lancia [LegaNonTrovataException], [GestioneMembriNonPermessaException]
  /// (chi esegue non e' amministratore, D13) o [MembroNonTrovatoException].
  Future<void> promuoviAdAmministratore({
    required String idLega,
    required String idMembro,
    required String idGiocatore,
  }) async {
    await _verificaAmministratore(idLega, idGiocatore);
    final (:MembroLega membro, membri: _) = await _verificaMembro(
      idLega,
      idMembro,
    );
    if (membro.amministratore) {
      return;
    }
    await _legaRepository.promuoviAdAdmin(idLega, idMembro);
  }

  /// Rimuove un membro dalla lega, togliendo anche il suo eventuale ruolo di
  /// amministratore (RF_LEG_3, TF_LEG_21).
  ///
  /// L'amministratore puo' rimuovere anche un altro amministratore o se
  /// stesso, ma non se e' l'unico: la lega deve avere almeno un
  /// amministratore (class diagram 1..*, D17, TF_LEG_22).
  /// Lancia [LegaNonTrovataException], [GestioneMembriNonPermessaException]
  /// (D13), [MembroNonTrovatoException] o [UnicoAmministratoreException].
  Future<void> rimuoviMembro({
    required String idLega,
    required String idMembro,
    required String idGiocatore,
  }) async {
    await _verificaAmministratore(idLega, idGiocatore);
    final (:MembroLega membro, :List<MembroLega> membri) =
        await _verificaMembro(idLega, idMembro);

    final int amministratori = membri
        .where((MembroLega m) => m.amministratore)
        .length;
    if (membro.amministratore && amministratori <= 1) {
      throw UnicoAmministratoreException();
    }

    try {
      await _legaRepository.rimuoviMembro(idLega, idMembro);
    } on AppException catch (error, stackTrace) {
      // Un altro amministratore e' uscito nel frattempo: il trigger del
      // database blocca la rimozione dell'ultimo amministratore (23514).
      if (error.code == _codiceUltimoAmministratore) {
        throw UnicoAmministratoreException(
          originalError: error,
          stackTrace: stackTrace,
        );
      }
      rethrow;
    }
  }

  /// Restituisce i dati della DashboardLega (RF_LEG_4, UI_LEG_3).
  ///
  /// [idGiocatore] e' chi apre la dashboard. Il riepilogo contiene la lega
  /// (con codice d'invito e scadenza), i membri con ruolo, se chi chiede e'
  /// amministratore (per i comandi riservati, D13), le prossime partite e lo
  /// storico (solo partite Conclusa, D17). Le statistiche di gol e assist
  /// sono rinviate a KCK-351 (decisione dei PM su KCK-340).
  /// Ordine dei controlli (decisione dei PM su KCK-340): lega, membri,
  /// appartenenza, poi partite, cosi' un non membro non legge le partite.
  /// Lancia [LegaNonTrovataException] se la lega non esiste o non e' visibile
  /// e [DashboardLegaNonVisibileException] se [idGiocatore] non e' membro
  /// (D17); gli errori di rete arrivano come AppException del repository.
  Future<
    ({
      Lega lega,
      List<MembroLega> membri,
      bool amministratore,
      List<Partita> prossimePartite,
      List<Partita> storico,
    })
  >
  visualizzaDashboardLega({
    required String idLega,
    required String idGiocatore,
  }) async {
    final Lega lega = await _trovaLega(idLega);
    final List<MembroLega> membri = await _legaRepository.findMembriConRuolo(
      idLega,
    );
    final MembroLega? chiChiede = membri
        .where((MembroLega m) => m.idGiocatore == idGiocatore)
        .firstOrNull;
    if (chiChiede == null) {
      throw DashboardLegaNonVisibileException(
        legaPubblica: lega.privacy == PrivacyLega.pubblica,
      );
    }
    final partite = await _gestionePartitaControl.visualizzaPartiteLega(idLega);
    return (
      lega: lega,
      membri: membri,
      amministratore: chiChiede.amministratore,
      prossimePartite: partite.prossime,
      storico: partite.storico,
    );
  }

  /// Restituisce la lega o lancia [LegaNonTrovataException].
  Future<Lega> _trovaLega(String idLega) async {
    final Lega? lega = await _legaRepository.findById(idLega);
    if (lega == null) {
      throw LegaNonTrovataException();
    }
    return lega;
  }

  /// Controlla che la lega esista e che [idGiocatore] la amministri (D13).
  ///
  /// Si fa prima di ogni altro controllo, cosi' un membro ordinario non
  /// scopre nulla sugli altri membri e la lega resta invariata.
  Future<void> _verificaAmministratore(
    String idLega,
    String idGiocatore,
  ) async {
    await _trovaLega(idLega);
    if (!await _legaRepository.isAmministratore(idLega, idGiocatore)) {
      throw GestioneMembriNonPermessaException();
    }
  }

  /// Cerca [idMembro] tra i membri della lega e restituisce il membro e
  /// l'intera lista, letta con un'unica chiamata al repository (KCK-276).
  ///
  /// Lancia [MembroNonTrovatoException] se non e' membro della lega.
  Future<({MembroLega membro, List<MembroLega> membri})> _verificaMembro(
    String idLega,
    String idMembro,
  ) async {
    final List<MembroLega> membri = await _legaRepository.findMembriConRuolo(
      idLega,
    );
    for (final MembroLega membro in membri) {
      if (membro.idGiocatore == idMembro) {
        return (membro: membro, membri: membri);
      }
    }
    throw MembroNonTrovatoException();
  }

  /// Normalizza un nome come l'indice univoco del database (D21).
  String _normalizzaNome(String nome) => nome.trim().toLowerCase();

  /// Controlla i dati del modulo nell'ordine dei campi di FormLega.
  ///
  /// Si ferma al primo campo non valido, cosi' la GUI evidenzia quello.
  ({String tipologiaMatch, String privacy}) _validaDati(
    String nome,
    String? tipologiaMatch,
    String? privacy,
  ) {
    if (nome.isEmpty) {
      throw DatiLegaNonValidiException(DatiLegaNonValidiException.nome);
    }
    // Si contano i caratteri (rune), non le unita' UTF-16: una lettera
    // accentata o un'emoji valgono un carattere.
    if (nome.runes.length > lunghezzaMassimaNome) {
      throw DatiLegaNonValidiException(
        DatiLegaNonValidiException.nome,
        messaggio:
            'Il nome puo\' avere al massimo $lunghezzaMassimaNome caratteri',
      );
    }
    if (tipologiaMatch == null ||
        !TipologiaMatch.valori.contains(tipologiaMatch)) {
      throw DatiLegaNonValidiException(
        DatiLegaNonValidiException.tipologiaMatch,
      );
    }
    if (privacy == null || !PrivacyLega.valori.contains(privacy)) {
      throw DatiLegaNonValidiException(DatiLegaNonValidiException.privacy);
    }
    return (tipologiaMatch: tipologiaMatch, privacy: privacy);
  }

  /// Genera un codice d'invito che nessun'altra lega usa (passo 4: "codice
  /// d'invito univoco").
  ///
  /// Le combinazioni sono molte (32^8), quindi una collisione e' rarissima;
  /// si riprova comunque qualche volta prima di rinunciare.
  Future<String> _generaCodiceInvito() async {
    for (var tentativo = 0; tentativo < _tentativiCodice; tentativo++) {
      final String codice = String.fromCharCodes(
        List<int>.generate(
          lunghezzaCodiceInvito,
          (_) => _caratteriCodice.codeUnitAt(
            _casuale.nextInt(_caratteriCodice.length),
          ),
        ),
      );
      if (await _legaRepository.findByCodiceInvito(codice) == null) {
        return codice;
      }
    }
    throw AppException.unexpected(
      originalError: StateError('Nessun codice d\'invito libero trovato.'),
    );
  }
}
