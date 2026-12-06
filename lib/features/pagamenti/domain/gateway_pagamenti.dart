// Interfaccia verso il fornitore di pagamento per gli accrediti.
//
// Il livello Domain usa questa astrazione e non dipende da alcun SDK
// Stripe o da altri dettagli del fornitore esterno.

/// Valori applicativi dell'esito della richiesta di pagamento.
///
/// Sono costanti String, non enum, per mantenere gli stati non modellati come
/// tipi distinti e rispettare la mappatura del class diagram.
abstract final class StatoRichiestaPagamento {
  /// La Checkout e' stata creata e il Giocatore puo' completare il pagamento.
  static const avviato = 'avviato';

  /// Il Giocatore ha annullato la Checkout.
  static const annullato = 'annullato';

  /// Il fornitore ha rifiutato il pagamento.
  static const rifiutato = 'rifiutato';

  /// La comunicazione si e' interrotta prima di ricevere l'esito.
  static const esitoNonPervenuto = 'esito_non_pervenuto';
}

/// Esito restituito dal Gateway per l'avvio o la conclusione del pagamento.
class EsitoRichiestaPagamento {
  /// Crea un esito; l'URL e' valorizzato solo quando la Checkout e' avviata.
  const EsitoRichiestaPagamento({required this.stato, this.checkoutUrl});

  /// Stato applicativo definito da [StatoRichiestaPagamento].
  final String stato;

  /// URL della Checkout restituito dal fornitore quando lo stato e' avviato.
  final String? checkoutUrl;
}

/// Esito del rimborso delle quote versate di una partita annullata
/// (RF_PAG_3): quante quote il server ha rimborsato e per quale importo
/// totale. Serve all'oracolo di TC_5.3_4 e alla GUI che mostra lo stato del
/// rimborso (KCK-324).
class EsitoRimborso {
  /// Crea l'esito con il numero di quote rimborsate e il totale in euro.
  const EsitoRimborso({required this.quoteRimborsate, required this.totale});

  /// Numero di quote passate a `rimborsata` in questa richiesta.
  final int quoteRimborsate;

  /// Somma degli importi rimborsati, in euro.
  final double totale;
}

abstract interface class GatewayPagamenti {
  /// Avvia il pagamento della quota e restituisce l'URL Checkout.
  ///
  /// Le operazioni definitive e gli esiti Stripe restano server-authoritative.
  Future<EsitoRichiestaPagamento> richiediPagamento(String quotaId);

  /// Dispone l'accredito della prenotazione indicata al gestore del campo.
  ///
  /// Il calcolo del netto e la creazione della transazione vengono svolti
  /// dalla Edge Function lato server, con DG1 e DG2.
  Future<void> disponiAccredito(String prenotazioneId);

  /// Dispone il rimborso delle quote versate della partita annullata
  /// [partitaId] (RF_PAG_3, D26/C21).
  ///
  /// Rimborso su Stripe, Transazioni `rimborso` e quote `rimborsata` li
  /// scrive solo la Edge Function lato server (DG1, D26): il client riceve
  /// soltanto l'esito. Gli errori arrivano come AppException con il codice
  /// stabile della funzione (es. `nessuna_quota_versata`).
  Future<EsitoRimborso> disponiRimborso(String partitaId);

  /// Avvia il collegamento dell'account di pagamento del Gestore del Campo
  /// (RF_ACC_1, D3, UI_GES_1 "Collega account") e restituisce l'URL della
  /// procedura guidata del fornitore, da aprire in un browser.
  ///
  /// L'account sul fornitore lo crea e lo salva la Edge Function lato server:
  /// il client non vede chiavi ne' dati bancari (RNF_IN_1). Gli errori
  /// arrivano come AppException con il codice stabile della funzione.
  Future<String> avviaCollegamentoAccount();
}
