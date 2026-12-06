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

  /// Elenco delle partite per cui e' stato richiesto il rimborso delle quote.
  final List<String> richiesteRimborso = [];

  /// Esito restituito a ogni richiesta di rimborso; i test lo sostituiscono
  /// per simulare il numero di quote e il totale rimborsati dal server.
  EsitoRimborso esitoRimborso = const EsitoRimborso(
    quoteRimborsate: 0,
    totale: 0,
  );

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

  /// Numero di richieste di collegamento dell'account fatte dal Gestore.
  int richiesteCollegamentoAccount = 0;

  @override
  /// Registra la richiesta e restituisce un URL fittizio, senza servizi esterni.
  Future<String> avviaCollegamentoAccount() async {
    richiesteCollegamentoAccount++;
    return 'https://onboarding.invalid/gestore';
  }

  @override
  /// Registra la richiesta di rimborso e restituisce [esitoRimborso], senza
  /// servizi esterni.
  Future<EsitoRimborso> disponiRimborso(String partitaId) async {
    richiesteRimborso.add(partitaId);
    return esitoRimborso;
  }
}
