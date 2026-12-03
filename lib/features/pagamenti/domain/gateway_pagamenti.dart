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
}
