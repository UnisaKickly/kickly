// Test di unita' di GestioneTransazioniControl per RF_PAG_2 (TC_5.2_1..4).
// Contiene anche RF_PAG_1 (TC_5.1_1..7) e RF_PAG_3 rimborso (TC_5.3_2..4,
// KCK-323; TC_5.3_1 e' in gestione_partita_control_test.dart).
//
// Un test per ogni test case della TCS sez. 1.5.1, 1.5.2 e 1.5.3
// (docs/test/C12_TCS.md): i
// Repository e il gateway sono mock mocktail, senza accesso reale a DB o Stripe.
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:kickly/features/pagamenti/domain/gestione_transazioni_control.dart';
import 'package:kickly/features/pagamenti/domain/gateway_pagamenti.dart';
import 'package:kickly/features/pagamenti/domain/quota.dart';
import 'package:kickly/features/pagamenti/domain/quota_repository.dart';
import 'package:kickly/features/pagamenti/domain/transazione.dart';
import 'package:kickly/features/pagamenti/domain/transazione_repository.dart';
import 'package:kickly/core/errors/app_exception.dart';

/// Mock del repository delle quote usato per isolare il Control nei test.
class _MockQuotaRepository extends Mock implements QuotaRepository {}

/// Mock del repository delle transazioni usato per isolare il Control nei test.
class _MockTransazioneRepository extends Mock
    implements TransazioneRepository {}

/// Mock del gateway usato per verificare gli accrediti disposti dal Control.
class _MockGatewayPagamenti extends Mock implements GatewayPagamenti {}

/// Esegue i test di unita' del Control per i pagamenti.
void main() {
  const partitaId = 'partita-pagamenti';
  const prenotazioneId = 'prenotazione-pagamenti';

  // Configura mock isolati per i test unitari delle scelte di RF_PAG_2.
  group('disponiAccredito con dipendenze mockate', () {
    late _MockQuotaRepository quoteMock;
    late _MockTransazioneRepository transazioniMock;
    late _MockGatewayPagamenti gatewayMock;
    late GestioneTransazioniControl controlMock;

    // Imposta quote complete, nessun accredito precedente e gateway valido.
    setUp(() {
      quoteMock = _MockQuotaRepository();
      transazioniMock = _MockTransazioneRepository();
      gatewayMock = _MockGatewayPagamenti();
      controlMock = GestioneTransazioniControl(
        transazioneRepository: transazioniMock,
        quotaRepository: quoteMock,
        gatewayPagamenti: gatewayMock,
      );

      when(() => quoteMock.tutteLeQuoteVersate(partitaId))
          .thenAnswer((_) async => true);
      when(() => quoteMock.countDaVersareByPartita(partitaId))
          .thenAnswer((_) async => 0);
      when(() => quoteMock.findDaVersareByPartita(partitaId))
          .thenAnswer((_) async => []);
      when(() => transazioniMock.findByPrenotazione(prenotazioneId))
          .thenAnswer((_) async => []);
      when(() => gatewayMock.disponiAccredito(prenotazioneId))
          .thenAnswer((_) async {});
    });

    // TC_5.2_1: quote incomplete; l'accredito viene rifiutato e non raggiunge il gateway.
    test('tc_5_2_1_quote_incomplete_non_dispongono_accredito', () async {
      when(() => quoteMock.tutteLeQuoteVersate(partitaId))
          .thenAnswer((_) async => false);
      when(() => quoteMock.countDaVersareByPartita(partitaId))
          .thenAnswer((_) async => 1);
      when(() => quoteMock.findDaVersareByPartita(partitaId)).thenAnswer(
        (_) async => [
          Quota(
            id: 'quota-mancante',
            partecipazioneId: 'partecipazione-mancante',
            importo: 6,
            statoVersamento: StatoVersamento.daVersare,
            termineVersamento: DateTime.utc(2026, 11, 27, 17),
          ),
        ],
      );

      await expectLater(
        controlMock.disponiAccredito(prenotazioneId, partitaId),
        throwsA(isA<QuoteIncompleteException>()),
      );

      verifyNever(() => gatewayMock.disponiAccredito(any()));
      verifyNever(() => transazioniMock.findByPrenotazione(any()));
      verifyNoMoreInteractions(transazioniMock);
    });

    // TC_5.2_2: account del Gestore non abilitato; il gateway rifiuta l'accredito.
    test('tc_5_2_2_account_gestore_non_abilitato', () async {
      when(() => gatewayMock.disponiAccredito(prenotazioneId)).thenAnswer(
        (_) => Future<void>.error(Exception('Account non abilitato')),
      );

      await expectLater(
        controlMock.disponiAccredito(prenotazioneId, partitaId),
        throwsA(isA<Exception>()),
      );

      verify(() => gatewayMock.disponiAccredito(prenotazioneId)).called(1);
      verify(() => transazioniMock.findByPrenotazione(prenotazioneId))
          .called(1);
      verifyNoMoreInteractions(transazioniMock);
    });

    // TC_5.2_3: errore del fornitore; l'accredito non viene confermato.
    test('tc_5_2_3_errore_fornitore_non_conferma_accredito', () async {
      when(() => gatewayMock.disponiAccredito(prenotazioneId)).thenAnswer(
        (_) => Future<void>.error(Exception('Errore di comunicazione')),
      );

      await expectLater(
        controlMock.disponiAccredito(prenotazioneId, partitaId),
        throwsA(isA<Exception>()),
      );

      verify(() => gatewayMock.disponiAccredito(prenotazioneId)).called(1);
      verify(() => transazioniMock.findByPrenotazione(prenotazioneId))
          .called(1);
      verifyNoMoreInteractions(transazioniMock);
    });

    // TC_5.2_4: con quote complete e gateway valido, l'accredito viene disposto.
    test('tc_5_2_4_accredito_disposto_con_successo', () async {
      await controlMock.disponiAccredito(prenotazioneId, partitaId);

      verify(() => gatewayMock.disponiAccredito(prenotazioneId)).called(1);
    });
  });

  // Isola il pagamento della quota usando esclusivamente repository e gateway mock.
  group('avviaPagamento con dipendenze mockate', () {
    const quotaId = 'quota-pagamento';
    const partitaPagamentoId = 'partita-pagamento';

    late _MockQuotaRepository quoteMock;
    late _MockTransazioneRepository transazioniMock;
    late _MockGatewayPagamenti gatewayMock;
    late GestioneTransazioniControl controlMock;

    // Crea una quota non pagata con termine successivo alle date dei test.
    Quota quotaDaVersare() => Quota(
      id: quotaId,
      partecipazioneId: 'partecipazione-pagamento',
      importo: 6,
      statoVersamento: StatoVersamento.daVersare,
      termineVersamento: DateTime.utc(2027, 1, 1),
    );

    // Crea la quota di test con lo stato restituito dal repository mock.
    Quota quotaConStato(String stato) => Quota(
      id: quotaId,
      partecipazioneId: 'partecipazione-pagamento',
      importo: 6,
      statoVersamento: stato,
      termineVersamento: DateTime.utc(2027, 1, 1),
    );

    // Prepara i mock per una partita valida con tre quote ancora mancanti.
    setUp(() {
      quoteMock = _MockQuotaRepository();
      transazioniMock = _MockTransazioneRepository();
      gatewayMock = _MockGatewayPagamenti();
      controlMock = GestioneTransazioniControl(
        transazioneRepository: transazioniMock,
        quotaRepository: quoteMock,
        gatewayPagamenti: gatewayMock,
      );

      when(() => quoteMock.leggiQuota(quotaId))
          .thenAnswer((_) async => quotaDaVersare());
      when(() => quoteMock.countDaVersareByPartita(partitaPagamentoId))
          .thenAnswer((_) async => 3);
    });

    // Preparazione TCS: Giocatore autenticato nella schermata di dettaglio;
    // partita Aperta (8 partecipanti su 10), quota di 6 euro, cerca il comando.
    // Esito atteso TCS: la partita non si trova nello stato Completa; il
    // comando non e' disponibile e nessun addebito viene effettuato
    // (UC_PAG_1, entry condition).
    test('tc_5_1_1_partita_non_completa', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenThrow(
        AppException(
          message: 'La partita non e\' completa.',
          code: 'partita_non_completa',
        ),
      );

      await expectLater(
        controlMock.avviaPagamento(quotaId),
        throwsA(isA<PartitaNonCompletaException>()),
      );

      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyZeroInteractions(transazioniMock);
    });

    // Preparazione TCS: Giocatore autenticato nella schermata di dettaglio;
    // partita Completa (10 partecipanti su 10), quota gia' versata per 6 euro.
    // Esito atteso TCS: quota gia' versata o giocatore non iscritto; in questo
    // caso appare "Quota già versata", il comando non e' disponibile e non
    // viene effettuato un nuovo addebito.
    test('tc_5_1_2_quota_gia_versata', () async {
      when(() => quoteMock.leggiQuota(quotaId))
          .thenAnswer((_) async => quotaConStato(StatoVersamento.versata));

      await expectLater(
        controlMock.avviaPagamento(quotaId),
        throwsA(isA<QuotaGiaVersataException>()),
      );

      verifyNever(() => gatewayMock.richiediPagamento(any()));
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyZeroInteractions(transazioniMock);
    });

    // Preparazione TCS: partita Completa al termine, quota da versare di 6 euro;
    // termine 28/10/2026 alle 20:00, ora corrente 21:30; il Giocatore cerca di
    // pagare dalla schermata di dettaglio.
    // Esito atteso TCS: comando non disponibile, il sistema segnala al
    // Giocatore che la partita e' stata annullata, la porta ad "Annullata" e
    // rimborsa le quote gia' versate (UC_PAG_1, A3; RF_PAG_3).
    test('tc_5_1_3_termine_versamento_scaduto', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenThrow(
        AppException(
          message: 'Il termine di versamento e\' scaduto.',
          code: 'termine_scaduto',
        ),
      );

      await expectLater(
        controlMock.avviaPagamento(quotaId),
        throwsA(isA<TermineVersamentoScadutoException>()),
      );

      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyZeroInteractions(transazioniMock);
    });

    // Preparazione TCS: Giocatore autenticato nel riepilogo, partita Completa,
    // quota da versare di 6 euro e termine alle 20:00; alle 15:00 preme «Annulla».
    // Esito atteso TCS: operazione annullata, ritorno alla pagina della partita
    // e nessun versamento registrato (UC_PAG_1, A1).
    test('tc_5_1_4_pagamento_annullato', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenAnswer(
        (_) async => const EsitoRichiestaPagamento(
          stato: StatoRichiestaPagamento.annullato,
        ),
      );

      await expectLater(
        controlMock.avviaPagamento(quotaId),
        throwsA(isA<PagamentoAnnullatoException>()),
      );

      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyZeroInteractions(transazioniMock);
    });

    // Preparazione TCS: Giocatore autenticato nel riepilogo, partita Completa,
    // quota da versare di 6 euro, termine alle 20:00, ora 15:00; pagamento
    // rifiutato (carta non autorizzata) dopo «Conferma e paga».
    // Esito atteso TCS: mancato addebito, quota non versata e nuovo tentativo
    // possibile entro il termine (UC_PAG_1, E1; UI_PAG_4).
    test('tc_5_1_5_pagamento_rifiutato', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenThrow(
        AppException(
          message: 'Il fornitore ha rifiutato il pagamento.',
          code: StatoRichiestaPagamento.rifiutato,
        ),
      );

      await expectLater(
        controlMock.avviaPagamento(quotaId),
        throwsA(isA<PagamentoRifiutatoException>()),
      );

      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyZeroInteractions(transazioniMock);
    });

    // Preparazione TCS: Giocatore autenticato nel riepilogo, partita Completa,
    // quota da versare di 6 euro, termine alle 20:00, ora 15:00; dopo
    // «Conferma e paga» la Checkout del fornitore rifiuta il pagamento (carta
    // non autorizzata) e il webhook segna la transazione come fallita; il
    // Giocatore rientra nell'app e il riepilogo verifica l'esito.
    // Esito atteso TCS: mancato addebito segnalato, quota ancora non versata e
    // nuovo tentativo possibile entro il termine (UC_PAG_1, E1; UI_PAG_4), non
    // un generico "verifica esito".
    test('tc_5_1_5_rientro_dalla_checkout_segnala_pagamento_fallito', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenAnswer(
        (_) async => const EsitoRichiestaPagamento(
          stato: StatoRichiestaPagamento.avviato,
          checkoutUrl: 'https://checkout.invalid/sessione',
        ),
      );

      final richiesta = await controlMock.avviaPagamento(quotaId);

      // Il webhook ha registrato il rifiuto del fornitore: l'unica
      // transazione di pagamento della quota e' fallita.
      when(() => transazioniMock.findByQuota(quotaId)).thenAnswer(
        (_) async => const [
          Transazione(
            id: 'transazione-fallita',
            quotaId: quotaId,
            tipo: TipoTransazione.pagamento,
            importo: 6,
            stato: StatoTransazione.fallita,
            riferimentoEsterno: 'cs_test_fallita',
          ),
        ],
      );

      final riepilogo = await controlMock.richiediRiepilogo(
        quotaId,
        partitaPagamentoId,
        verificaEsito: true,
      );

      // Esito negativo segnalato alla GUI (UI_PAG_4).
      expect(richiesta.checkoutUrl, 'https://checkout.invalid/sessione');
      expect(riepilogo.ultimoPagamentoFallito, isTrue);
      // Stato dopo l'operazione: quota ancora da versare, quindi il nuovo
      // tentativo resta consentito, e quote mancanti invariate.
      expect(riepilogo.quota.statoVersamento, StatoVersamento.daVersare);
      expect(riepilogo.quoteMancanti, 3);
      // Nessun addebito registrato dal client.
      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verify(() => transazioniMock.findByQuota(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
    });

    // Preparazione TCS: Giocatore autenticato nel riepilogo, partita Completa,
    // quota da versare di 6 euro, termine alle 20:00, ora 15:00; interruzione
    // di rete dopo «Conferma e paga».
    // Esito atteso TCS: quota non versata, nessun addebito registrato e invito
    // a verificare prima di riprovare (UC_PAG_1, E2).
    test('tc_5_1_6_esito_pagamento_non_pervenuto', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenThrow(
        AppException(
          message: 'Esito del pagamento non disponibile.',
          code: StatoRichiestaPagamento.esitoNonPervenuto,
        ),
      );

      await expectLater(
        controlMock.avviaPagamento(quotaId),
        throwsA(isA<EsitoPagamentoNonPervenutoException>()),
      );

      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyZeroInteractions(transazioniMock);
    });

    // Preparazione TCS: Giocatore autenticato nel riepilogo, partita Completa,
    // quota da versare di 6 euro, termine alle 20:00, ora 15:00; pagamento
    // autorizzato e confermato, con 3 quote ancora mancanti.
    // Esito atteso TCS: quota registrata come versata, quote mancanti da 3 a 2
    // e conferma dell'avvenuto versamento (UC_PAG_1, passo 6; UI_PAG_3).
    // Il versamento lo registra il server (webhook, D26): il Control avvia la
    // Checkout e, al ritorno, il riepilogo mostra la quota versata.
    test('tc_5_1_7_pagamento_avviato_e_stato_aggiornato', () async {
      when(() => gatewayMock.richiediPagamento(quotaId)).thenAnswer(
        (_) async => const EsitoRichiestaPagamento(
          stato: StatoRichiestaPagamento.avviato,
          checkoutUrl: 'https://checkout.invalid/sessione',
        ),
      );

      final prima = await controlMock.richiediRiepilogo(
        quotaId,
        partitaPagamentoId,
      );
      final richiesta = await controlMock.avviaPagamento(quotaId);

      // Il webhook registra il versamento: la quota passa a versata e le
      // quote mancanti scendono da 3 a 2.
      when(() => quoteMock.leggiQuota(quotaId))
          .thenAnswer((_) async => quotaConStato(StatoVersamento.versata));
      when(() => quoteMock.countDaVersareByPartita(partitaPagamentoId))
          .thenAnswer((_) async => 2);
      final dopo = await controlMock.richiediRiepilogo(
        quotaId,
        partitaPagamentoId,
      );

      expect(richiesta.checkoutUrl, 'https://checkout.invalid/sessione');
      expect(prima.quoteMancanti, 3);
      expect(dopo.quota.statoVersamento, StatoVersamento.versata);
      expect(dopo.quoteMancanti, 2);
      verify(() => gatewayMock.richiediPagamento(quotaId)).called(1);
      verifyNever(() => quoteMock.registraVersamento(any()));
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
    });
  });

  // RF_PAG_3 Rimborso quote (KCK-323): un test per TC_5.3_2..4 (C12_TP.md
  // sez. 11.5.3, C12_TCS.md sez. 1.5.3). Il gateway mock risponde come la
  // Edge Function `pagamenti` (azione rimborsa_quote): il Control non scrive
  // su quote o transazioni, traduce soltanto l'esito del server.
  group('rimborsaQuote con dipendenze mockate', () {
    // Partita "Calcetto 5 vs 5 - Centro Sportivo Arechi, Campo 2", annullata
    // per scadenza del termine di pagamento (28/10/2026, 20:00).
    const partitaAnnullataId = 'partita-arechi-campo-2';

    late _MockQuotaRepository quoteMock;
    late _MockTransazioneRepository transazioniMock;
    late _MockGatewayPagamenti gatewayMock;
    late GestioneTransazioniControl controlMock;

    setUp(() {
      quoteMock = _MockQuotaRepository();
      transazioniMock = _MockTransazioneRepository();
      gatewayMock = _MockGatewayPagamenti();
      controlMock = GestioneTransazioniControl(
        transazioneRepository: transazioniMock,
        quotaRepository: quoteMock,
        gatewayPagamenti: gatewayMock,
      );
    });

    /// Nessuna scrittura del client su quote o transazioni (D26).
    void nessunaScritturaSulleQuote() {
      verifyNever(() => quoteMock.updateStatoVersamento(any(), any()));
      verifyNever(() => quoteMock.registraVersamento(any()));
    }

    // TC_5.3_2 (CAP2, PQV1). Preparazione: partita Completa annullata per
    // scadenza del termine, 0 quote versate su 10; il server risponde
    // nessuna_quota_versata.
    // Esito atteso (TCS TC_5.3_2): nessuna quota versata da rimborsare; la
    // partita passa ad "Annullata" e nessun rimborso viene avviato.
    test('tc_5_3_2_nessuna_quota_versata_nessun_rimborso', () async {
      when(() => gatewayMock.disponiRimborso(partitaAnnullataId)).thenThrow(
        AppException(
          message: 'La richiesta di rimborso non e\' stata completata.',
          code: 'nessuna_quota_versata',
        ),
      );

      await expectLater(
        controlMock.rimborsaQuote(partitaAnnullataId),
        throwsA(isA<NessunaQuotaVersataException>()),
      );
      nessunaScritturaSulleQuote();
    });

    // TC_5.3_3 (CAP2, PQV2, ERM1). Preparazione: partita Completa annullata
    // per scadenza, 9 quote versate da 6,00 euro (totale 54,00 euro); il
    // fornitore esterno rifiuta il rimborso (rimborso_rifiutato).
    // Esito atteso (TCS TC_5.3_3): errore del fornitore esterno; le quote
    // versate non risultano rimborsate.
    test('tc_5_3_3_rimborso_rifiutato_quote_non_rimborsate', () async {
      when(() => gatewayMock.disponiRimborso(partitaAnnullataId)).thenThrow(
        AppException(
          message: 'La richiesta di rimborso non e\' stata completata.',
          code: 'rimborso_rifiutato',
        ),
      );

      await expectLater(
        controlMock.rimborsaQuote(partitaAnnullataId),
        throwsA(isA<RimborsoNonRiuscitoException>()),
      );
      nessunaScritturaSulleQuote();
    });

    // TC_5.3_4 (CAP2, PQV2, ERM2). Preparazione: partita Completa annullata
    // per scadenza, 9 quote versate da 6,00 euro; il fornitore conferma il
    // rimborso di tutte le quote.
    // Esito atteso (TCS TC_5.3_4): la partita risulta "Annullata" e le 9
    // quote versate (totale 54,00 euro) vengono rimborsate ai Giocatori.
    test('tc_5_3_4_rimborso_di_tutte_le_quote_versate', () async {
      when(() => gatewayMock.disponiRimborso(partitaAnnullataId)).thenAnswer(
        (_) async => const EsitoRimborso(quoteRimborsate: 9, totale: 54.0),
      );

      final esito = await controlMock.rimborsaQuote(partitaAnnullataId);

      expect(esito.quoteRimborsate, 9);
      expect(esito.totale, 54.0);
      verify(() => gatewayMock.disponiRimborso(partitaAnnullataId)).called(1);
      nessunaScritturaSulleQuote();
    });
  });
}
