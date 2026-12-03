// Test di unita' di GestioneTransazioniControl per RF_PAG_2 (TC_5.2_1..4).
//
// Un test per ogni test case della TCS sez. 1.5.2 (docs/test/C12_TCS.md): i
// Repository e il gateway sono mock mocktail, senza accesso reale a DB o Stripe.
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:kickly/features/pagamenti/domain/gestione_transazioni_control.dart';
import 'package:kickly/features/pagamenti/domain/gateway_pagamenti.dart';
import 'package:kickly/features/pagamenti/domain/quota.dart';
import 'package:kickly/features/pagamenti/domain/quota_repository.dart';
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
}
