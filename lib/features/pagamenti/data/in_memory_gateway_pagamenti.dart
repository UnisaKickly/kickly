import '../domain/gateway_pagamenti.dart';

// Implementazione in memoria del gateway per test dei Control.
//
// Registra le richieste senza usare servizi esterni: i test verificano che
// il Control disponga una sola volta l'accredito nei casi validi.
class InMemoryGatewayPagamenti implements GatewayPagamenti {
  /// Elenco delle prenotazioni per cui e' stata richiesta la disposizione.
  final List<String> richiesteAccredito = [];

  /// Elenco delle quote per cui e' stata avviata una richiesta di pagamento.
  final List<String> richiestePagamento = [];

  /// Registra la richiesta e restituisce un URL fittizio senza servizi esterni.
  @override
  Future<EsitoRichiestaPagamento> richiediPagamento(String quotaId) async {
    richiestePagamento.add(quotaId);
    return EsitoRichiestaPagamento(
      stato: StatoRichiestaPagamento.avviato,
      checkoutUrl: 'https://checkout.invalid/$quotaId',
    );
  }

  @override
  /// Registra la richiesta del gateway per il test.
  Future<void> disponiAccredito(String prenotazioneId) async {
    richiesteAccredito.add(prenotazioneId);
  }
}
