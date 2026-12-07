import '../domain/gateway_pagamenti.dart';
import '../domain/quota.dart';
import '../domain/quota_repository.dart';
import '../domain/transazione.dart';
import '../domain/transazione_repository.dart';

import 'package:kickly/core/errors/app_exception.dart';

/// Errore applicativo restituito quando il pagamento e' richiesto prima che la
/// partita raggiunga il numero di partecipanti previsto.
class PartitaNonCompletaException extends AppException {
  /// Crea l'errore leggibile per il Giocatore.
  PartitaNonCompletaException()
    : super(
        message: 'La partita non e\' ancora completa.',
        code: 'partita_non_completa',
      );
}

/// Errore applicativo per una quota che non puo' essere pagata di nuovo.
class QuotaGiaVersataException extends AppException {
  /// Crea l'errore leggibile per il Giocatore.
  QuotaGiaVersataException()
    : super(
        message: 'La quota risulta gia\' versata.',
        code: 'quota_gia_versata',
      );
}

/// Errore applicativo per una quota rimborsata o una partecipazione non valida.
class QuotaNonPagabileException extends AppException {
  /// Crea l'errore leggibile per il Giocatore.
  QuotaNonPagabileException()
    : super(
        message: 'La quota non puo\' essere pagata.',
        code: 'quota_non_pagabile',
      );
}

/// Errore applicativo restituito quando e' scaduto il termine di versamento.
class TermineVersamentoScadutoException extends AppException {
  /// Crea l'errore leggibile per il Giocatore.
  TermineVersamentoScadutoException()
    : super(
        message: 'Il termine per il versamento della quota e\' scaduto.',
        code: 'termine_scaduto',
      );
}

/// Errore applicativo per l'annullamento della Checkout da parte del Giocatore.
class PagamentoAnnullatoException extends AppException {
  /// Crea l'errore leggibile per il Giocatore.
  PagamentoAnnullatoException()
    : super(
        message: 'Il pagamento e\' stato annullato.',
        code: StatoRichiestaPagamento.annullato,
      );
}

/// Errore applicativo per il rifiuto del pagamento da parte del fornitore.
class PagamentoRifiutatoException extends AppException {
  /// Crea l'errore leggibile per il Giocatore.
  PagamentoRifiutatoException()
    : super(
        message: 'Il pagamento e\' stato rifiutato. Puoi riprovare.',
        code: StatoRichiestaPagamento.rifiutato,
      );
}

/// Errore applicativo quando non e' possibile confermare l'esito del pagamento.
class EsitoPagamentoNonPervenutoException extends AppException {
  /// Crea l'errore che invita a verificare prima di ripetere il pagamento.
  EsitoPagamentoNonPervenutoException()
    : super(
        message:
            'Esito del pagamento non disponibile. Verifica prima di riprovare.',
        code: StatoRichiestaPagamento.esitoNonPervenuto,
      );
}

// Eccezione applicativa per l'accredito richiesto prima del versamento di
// tutte le quote della partita.
class QuoteIncompleteException extends AppException {
  /// Crea l'errore leggibile per l'utente.
  QuoteIncompleteException()
    : super(
        message: 'Non tutte le quote della partita sono state versate.',
        code: 'quote_incomplete',
      );
}

// Eccezione applicativa contro il doppio accredito della stessa prenotazione
// (DG2 e RNF_A_3).
class DoppioAccreditoException extends AppException {
  /// Crea l'errore leggibile per l'utente.
  DoppioAccreditoException()
    : super(
        message:
            'L\'accredito per questa prenotazione e\' gia\' stato disposto.',
        code: 'doppio_accredito',
      );
}

/// Nessuna quota versata da rimborsare per la partita annullata (RF_PAG_3,
/// scelta PQV1 del Test Plan, TC_5.3_2): non parte nessun rimborso.
///
/// GestionePartitaControl.gestisciAnnullamento la ignora: l'annullamento di
/// una partita senza pagamenti e' comunque riuscito.
class NessunaQuotaVersataException extends AppException {
  /// Crea l'errore leggibile per l'utente.
  NessunaQuotaVersataException()
    : super(
        message: 'Nessuna quota versata da rimborsare per questa partita.',
        code: 'nessuna_quota_versata',
      );
}

/// Il fornitore esterno ha rifiutato il rimborso o non e' raggiungibile
/// (RF_PAG_3, scelta ERM1 del Test Plan, TC_5.3_3): le quote non ancora
/// rimborsate restano versate e il rimborso si puo' ritentare.
class RimborsoNonRiuscitoException extends AppException {
  /// Crea l'errore leggibile per l'utente.
  RimborsoNonRiuscitoException({super.originalError, super.stackTrace})
    : super(
        message:
            'Il rimborso delle quote non e\' riuscito. Riprova piu\' tardi.',
        code: 'rimborso_non_riuscito',
      );
}

/// Coordina il pagamento delle quote e la disposizione degli accrediti.
///
/// Le Edge Functions e il webhook mantengono autorita' su transazioni e
/// transizioni di stato; il Control valida le letture disponibili e traduce
/// gli esiti applicativi senza scrivere sui repository.
class GestioneTransazioniControl {
  /// Crea il Control con i repository di sola lettura e il gateway.
  GestioneTransazioniControl({
    required this.transazioneRepository,
    required this.quotaRepository,
    required this.gatewayPagamenti,
  });

  final TransazioneRepository transazioneRepository;
  final QuotaRepository quotaRepository;
  final GatewayPagamenti gatewayPagamenti;

  /// Legge la quota e il numero di quote ancora da versare per il riepilogo.
  ///
  /// La lettura serve alla GUI senza trasferire al client responsabilita' di
  /// scrittura o conferma del pagamento. La GUI la richiama anche al ritorno
  /// dalla Checkout, quando il webhook ha gia' registrato il versamento
  /// (UC_PAG_1, passo 6, TC_5.1_7).
  ///
  /// Con [verificaEsito] (rientro dalla Checkout) e quota ancora da versare
  /// legge anche le Transazioni della quota: se il webhook ha gia' registrato
  /// il pagamento come fallito, `ultimoPagamentoFallito` e' vero e la GUI
  /// segnala il mancato addebito con un nuovo tentativo (UC_PAG_1 E1,
  /// TC_5.1_5) invece di invitare a verificare l'esito (E2, TC_5.1_6).
  /// Al primo caricamento la lettura non serve e non viene fatta.
  Future<({Quota quota, int quoteMancanti, bool ultimoPagamentoFallito})>
  richiediRiepilogo(
    String quotaId,
    String partitaId, {
    bool verificaEsito = false,
  }) async {
    final quota = await _leggiQuota(quotaId);
    final quoteMancanti = await quotaRepository.countDaVersareByPartita(
      partitaId,
    );
    final bool ultimoPagamentoFallito =
        verificaEsito &&
        quota.statoVersamento == StatoVersamento.daVersare &&
        _ultimoPagamentoFallito(
          await transazioneRepository.findByQuota(quotaId),
        );
    return (
      quota: quota,
      quoteMancanti: quoteMancanti,
      ultimoPagamentoFallito: ultimoPagamentoFallito,
    );
  }

  /// Dice se l'ultimo tentativo di pagamento della quota e' fallito.
  ///
  /// Il server tiene al massimo un pagamento non fallito per quota (D27): se
  /// non ce n'e' uno `in_attesa` o `completata` ma almeno uno e' `fallita`,
  /// l'ultimo tentativo non e' andato a buon fine e nessun importo e' stato
  /// addebitato. Con un pagamento ancora `in_attesa` l'esito non e' noto.
  bool _ultimoPagamentoFallito(List<Transazione> transazioni) {
    final pagamenti = transazioni.where(
      (transazione) => transazione.tipo == TipoTransazione.pagamento,
    );
    return pagamenti.isNotEmpty &&
        pagamenti.every(
          (transazione) => transazione.stato == StatoTransazione.fallita,
        );
  }

  /// Restituisce la quota del Giocatore per la partita, o null se non ne ha
  /// ancora una (la partita non e' Completa o il Giocatore non partecipa).
  ///
  /// Metodo aggiunto dai PM (D26): la GUI della partita deve conoscere l'id
  /// della quota per aprire il pagamento (`/pagamento/:quotaId/:partitaId`) e
  /// non puo' leggere i repository. Solo lettura, nessuna scrittura (D26).
  /// Gli errori di rete arrivano come AppException del repository.
  Future<Quota?> leggiQuotaGiocatore({
    required String partitaId,
    required String idGiocatore,
  }) {
    return quotaRepository.findByGiocatoreEPartita(idGiocatore, partitaId);
  }

  /// Indica se per la quota esiste un pagamento ancora in attesa di esito.
  ///
  /// Dashboard usa la Transazione server-authoritative invece del flag locale
  /// della schermata Checkout, che non sopravvive al cambio di rotta.
  Future<bool> pagamentoInVerifica(String quotaId) async {
    final List<Transazione> transazioni = await transazioneRepository
        .findByQuota(quotaId);
    return transazioni.any(
      (Transazione transazione) =>
          transazione.tipo == TipoTransazione.pagamento &&
          transazione.stato == StatoTransazione.inAttesa,
    );
  }

  /// Avvia il pagamento della quota e restituisce l'URL della Checkout.
  ///
  /// Non rilegge lo stato dopo la richiesta: il Giocatore non ha ancora
  /// pagato, la quota diventa `versata` solo quando il webhook (D26) registra
  /// l'esito. Per mostrare la conferma, la GUI richiama [richiediRiepilogo].
  /// Prima del Gateway controlla che la quota sia ancora da versare, cosi'
  /// una quota gia' versata (TC_5.1_2) non produce un nuovo addebito.
  Future<EsitoRichiestaPagamento> avviaPagamento(String quotaId) async {
    final quota = await _leggiQuota(quotaId);
    if (quota.statoVersamento == StatoVersamento.versata) {
      throw QuotaGiaVersataException();
    }
    if (quota.statoVersamento != StatoVersamento.daVersare) {
      throw QuotaNonPagabileException();
    }

    final richiesta = await _richiediPagamento(quotaId);
    if (richiesta.stato != StatoRichiestaPagamento.avviato) {
      _lanciaEsitoPagamento(richiesta.stato);
    }
    if (richiesta.checkoutUrl == null || richiesta.checkoutUrl!.isEmpty) {
      throw AppException.unexpected(originalError: richiesta);
    }
    return richiesta;
  }

  /// Legge la quota o segnala che non esiste o non e' visibile al Giocatore.
  Future<Quota> _leggiQuota(String quotaId) async {
    final quota = await quotaRepository.leggiQuota(quotaId);
    if (quota == null) {
      throw AppException(
        message: 'La quota richiesta non e\' disponibile.',
        code: 'quota_non_trovata',
      );
    }
    return quota;
  }

  /// Invoca il Gateway e converte i codici applicativi della Edge Function.
  Future<EsitoRichiestaPagamento> _richiediPagamento(String quotaId) async {
    try {
      return await gatewayPagamenti.richiediPagamento(quotaId);
    } on AppException catch (error) {
      switch (error.code) {
        case 'partita_non_completa':
          throw PartitaNonCompletaException();
        case 'quota_gia_versata':
          throw QuotaGiaVersataException();
        case 'non_iscritto':
        case 'quota_rimborsata':
          throw QuotaNonPagabileException();
        case 'termine_scaduto':
          throw TermineVersamentoScadutoException();
        case StatoRichiestaPagamento.annullato:
          throw PagamentoAnnullatoException();
        case StatoRichiestaPagamento.rifiutato:
          throw PagamentoRifiutatoException();
        case StatoRichiestaPagamento.esitoNonPervenuto:
          throw EsitoPagamentoNonPervenutoException();
        default:
          rethrow;
      }
    }
  }

  /// Trasforma un esito terminale del Gateway nell'errore applicativo previsto.
  Never _lanciaEsitoPagamento(String stato) {
    switch (stato) {
      case StatoRichiestaPagamento.annullato:
        throw PagamentoAnnullatoException();
      case StatoRichiestaPagamento.rifiutato:
        throw PagamentoRifiutatoException();
      case StatoRichiestaPagamento.esitoNonPervenuto:
        throw EsitoPagamentoNonPervenutoException();
      default:
        throw AppException.unexpected(originalError: stato);
    }
  }

  /// Dispone l'accredito dopo aver verificato quote, prenotazione e idempotenza.
  ///
  /// La partita associata alla prenotazione e' verificata tramite le quote
  /// della prenotazione. Lo stato della prenotazione e il collegamento Stripe
  /// sono controllati dalla Edge Function lato server.
  Future<void> disponiAccredito(String prenotazioneId, String partitaId) async {
    final tutteVersate = await quotaRepository.tutteLeQuoteVersate(partitaId);
    if (!tutteVersate) {
      throw QuoteIncompleteException();
    }

    final transazioni = await transazioneRepository.findByPrenotazione(
      prenotazioneId,
    );
    final accreditoEsistente = transazioni.any(
      (transazione) =>
          transazione.tipo == TipoTransazione.accredito &&
          transazione.stato != StatoTransazione.fallita,
    );
    if (accreditoEsistente) {
      throw DoppioAccreditoException();
    }

    await gatewayPagamenti.disponiAccredito(prenotazioneId);
  }

  /// Rimborsa ai Giocatori le quote gia' versate della partita annullata
  /// [partitaId] (RF_PAG_3 RimborsoQuote, D6) e restituisce quante quote e
  /// quale totale sono stati rimborsati.
  ///
  /// La chiama GestionePartitaControl.gestisciAnnullamento (dipendenza
  /// ammessa Partite -> Pagamenti di component.puml). Il Control non scrive
  /// su quote o transazioni: rimborso su Stripe, Transazioni `rimborso` e
  /// quote `rimborsata` li fa la Edge Function `pagamenti` tramite
  /// [GatewayPagamenti.disponiRimborso] (DG1, D26). Qui si traducono i
  /// codici del server:
  /// - `nessuna_quota_versata` -> [NessunaQuotaVersataException] (PQV1);
  /// - `rimborso_rifiutato`, `servizio_pagamento_non_disponibile` ->
  ///   [RimborsoNonRiuscitoException] (ERM1);
  /// - ogni altro errore si rilancia invariato.
  Future<EsitoRimborso> rimborsaQuote(String partitaId) async {
    try {
      return await gatewayPagamenti.disponiRimborso(partitaId);
    } on AppException catch (errore, stackTrace) {
      switch (errore.code) {
        case 'nessuna_quota_versata':
          throw NessunaQuotaVersataException();
        case 'rimborso_rifiutato':
        case 'servizio_pagamento_non_disponibile':
          throw RimborsoNonRiuscitoException(
            originalError: errore,
            stackTrace: stackTrace,
          );
        default:
          rethrow;
      }
    }
  }

  /// Avvia il collegamento dell'account di pagamento del Gestore del Campo
  /// (RF_ACC_1, D3) e restituisce l'URL della procedura guidata del fornitore.
  ///
  /// La DashboardGestore lo apre in un browser. Tutto il resto (creazione
  /// dell'account sul fornitore, salvataggio dell'identificativo) lo fa la
  /// Edge Function `pagamenti` (DG1, RNF_IN_1). Gli errori del gateway
  /// arrivano invariati alla GUI.
  Future<String> avviaCollegamentoAccount() {
    return gatewayPagamenti.avviaCollegamentoAccount();
  }

  /// Riepilogo degli accrediti del Gestore del Campo [gestoreCampoId] per la
  /// DashboardGestore (UI_GES_4 "Prenotazioni e accrediti", RF_PAG_2).
  ///
  /// [movimenti] sono gli accrediti dal piu' recente (quelli senza data
  /// dell'esito, cioe' ancora in attesa, per primi); [totaleAccreditato] somma
  /// quelli `completata` (gia' disposti dal fornitore) e [totaleInAttesa]
  /// quelli `in_attesa`. Gli accrediti `fallita` compaiono tra i movimenti ma
  /// non nei totali. Importi arrotondati al centesimo.
  Future<
    ({
      List<Transazione> movimenti,
      double totaleAccreditato,
      double totaleInAttesa,
    })
  >
  riepilogoAccrediti(String gestoreCampoId) async {
    final accrediti = (await consultaAccrediti(gestoreCampoId))
        .where((t) => t.tipo == TipoTransazione.accredito)
        .toList();
    accrediti.sort((a, b) {
      final da = a.dataEsito;
      final db = b.dataEsito;
      if (da == null && db == null) return 0;
      if (da == null) return -1;
      if (db == null) return 1;
      return db.compareTo(da);
    });
    double somma(String stato) =>
        (accrediti
                    .where((t) => t.stato == stato)
                    .fold<double>(0, (totale, t) => totale + t.importo) *
                100)
            .roundToDouble() /
        100;
    return (
      movimenti: accrediti,
      totaleAccreditato: somma(StatoTransazione.completata),
      totaleInAttesa: somma(StatoTransazione.inAttesa),
    );
  }

  /// Consulta gli accrediti del Gestore del Campo per la DashboardGestore.
  ///
  /// Non modifica transazioni: restituisce soltanto i dati letti dal repository.
  Future<List<Transazione>> consultaAccrediti(String gestoreCampoId) {
    return transazioneRepository.findByGestoreCampo(gestoreCampoId);
  }
}
