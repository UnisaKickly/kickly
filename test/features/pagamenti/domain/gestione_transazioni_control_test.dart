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
}
