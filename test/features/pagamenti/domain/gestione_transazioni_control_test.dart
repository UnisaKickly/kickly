// Test applicativi per RF_PAG_2.
//
// Coprono TF_PAG_01, TF_PAG_02, TF_PAG_08 e TF_PAG_11.
// Preparazione ed esiti attesi sono presi da UC_PAG_1 e dal category partition;
// repository e gateway sono in memoria, senza accesso reale al DB.
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:kickly/features/pagamenti/data/in_memory_gateway_pagamenti.dart';
import 'package:kickly/features/pagamenti/data/in_memory_quota_repository.dart';
import 'package:kickly/features/pagamenti/data/in_memory_transazione_repository.dart';
import 'package:kickly/features/pagamenti/domain/gestione_transazioni_control.dart';
import 'package:kickly/features/pagamenti/domain/gateway_pagamenti.dart';
import 'package:kickly/features/pagamenti/domain/quota.dart';
import 'package:kickly/features/pagamenti/domain/quota_repository.dart';
import 'package:kickly/features/pagamenti/domain/transazione.dart';
import 'package:kickly/features/pagamenti/domain/transazione_repository.dart';

/// Mock del repository delle quote usato per isolare il Control nei test.
class _MockQuotaRepository extends Mock implements QuotaRepository {}

/// Mock del repository delle transazioni usato per isolare il Control nei test.
class _MockTransazioneRepository extends Mock
    implements TransazioneRepository {}

/// Mock del gateway usato per verificare gli accrediti disposti dal Control.
class _MockGatewayPagamenti extends Mock implements GatewayPagamenti {}

/// Esegue i test applicativi e unitari del Control per i pagamenti.
void main() {
  const partitaId = 'partita-pagamenti';
  const prenotazioneId = 'prenotazione-pagamenti';

  /// Crea una quota coerente con i dati usati dai test applicativi.
  Quota quota({
    required String id,
    required String partecipazioneId,
    String stato = StatoVersamento.versata,
  }) {
    return Quota(
      id: id,
      partecipazioneId: partecipazioneId,
      importo: 6,
      statoVersamento: stato,
      termineVersamento: DateTime.utc(2026, 11, 27, 17),
    );
  }

  late InMemoryQuotaRepository quote;
  late InMemoryTransazioneRepository transazioni;
  late InMemoryGatewayPagamenti gateway;
  late GestioneTransazioniControl control;

  setUp(() async {
    quote = InMemoryQuotaRepository();
    quote.collegaPartecipazioneAPartita('partecipazione-1', partitaId);
    quote.collegaPartecipazioneAPartita('partecipazione-2', partitaId);
    await quote.createQuota(
      quota(id: 'quota-1', partecipazioneId: 'partecipazione-1'),
    );
    await quote.createQuota(
      quota(id: 'quota-2', partecipazioneId: 'partecipazione-2'),
    );

    transazioni = InMemoryTransazioneRepository();
    gateway = InMemoryGatewayPagamenti();
    control = GestioneTransazioniControl(
      transazioneRepository: transazioni,
      quotaRepository: quote,
      gatewayPagamenti: gateway,
    );
  });

  // TF_PAG_02: ultima quota versata e account Gestore collegato.
  // Preparazione: tutte le quote della partita sono versate.
  // Esito atteso lato Control: viene disposta una sola richiesta di accredito;
  // il calcolo al netto della commissione resta nella Edge Function server.
  test('tf_pag_02_ultimaQuotaAccreditataAlGestore', () async {
    await control.disponiAccredito(prenotazioneId, partitaId);

    expect(gateway.richiesteAccredito, [prenotazioneId]);
  });

  // TF_PAG_11: ultima quota versata e account Stripe del Gestore non collegato.
  // Preparazione: tutte le quote sono versate e il Control non dispone dati
  // sull'account del Gestore presso il fornitore.
  // Esito atteso lato Control: invoca gatewayPagamenti.disponiAccredito una volta.
  // La verifica dell'account Stripe e la registrazione dello stato in_attesa
  // spettano alla Edge Function lato server.
  test('tf_pag_11_accountGestoreNonCollegatoInvocaGateway', () async {
    await control.disponiAccredito(prenotazioneId, partitaId);

    expect(gateway.richiesteAccredito, [prenotazioneId]);
    expect(await transazioni.findByPrenotazione(prenotazioneId), isEmpty);
  });

  // TF_PAG_01: restano quote incomplete.
  // Preparazione: almeno una quota della partita e' da versare.
  // Esito atteso: l'accredito viene rifiutato e il gateway non riceve chiamate.
  test('tf_pag_01_quoteIncompleteNonDispongonoAccredito', () async {
    await quote.updateStatoVersamento('quota-2', StatoVersamento.daVersare);

    await expectLater(
      control.disponiAccredito(prenotazioneId, partitaId),
      throwsA(isA<QuoteIncompleteException>()),
    );
    expect(gateway.richiesteAccredito, isEmpty);
  });

  // TF_PAG_08: doppio accredito con riferimento gia' registrato.
  // Preparazione: esiste un accredito della prenotazione gia' completato.
  // Esito atteso: il Control rifiuta la seconda disposizione e il gateway non
  // riceve altre chiamate.
  test('tf_pag_08_doppioAccreditoRifiutato', () async {
    transazioni = InMemoryTransazioneRepository(
      transazioni: [
        Transazione(
          id: 'accredito-esistente',
          prenotazioneId: prenotazioneId,
          gestoreCampoId: 'gestore-pagamenti',
          tipo: TipoTransazione.accredito,
          importo: 57,
          stato: StatoTransazione.completata,
          riferimentoEsterno: 'evt-accredito-esistente',
        ),
      ],
    );
    control = GestioneTransazioniControl(
      transazioneRepository: transazioni,
      quotaRepository: quote,
      gatewayPagamenti: gateway,
    );

    await expectLater(
      control.disponiAccredito(prenotazioneId, partitaId),
      throwsA(isA<DoppioAccreditoException>()),
    );
    expect(gateway.richiesteAccredito, isEmpty);
  });

  test('accreditoFallitaNonImpedisceUnaNuovaDisposizione', () async {
    // Preparazione: esiste un tentativo precedentemente fallito.
    // Esito atteso: il Control puo' disporre di nuovo l'accredito.
    transazioni = InMemoryTransazioneRepository(
      transazioni: [
        Transazione(
          id: 'accredito-fallito',
          prenotazioneId: prenotazioneId,
          gestoreCampoId: 'gestore-pagamenti',
          tipo: TipoTransazione.accredito,
          importo: 57,
          stato: StatoTransazione.fallita,
          riferimentoEsterno: 'evt-accredito-fallito',
        ),
      ],
    );
    control = GestioneTransazioniControl(
      transazioneRepository: transazioni,
      quotaRepository: quote,
      gatewayPagamenti: gateway,
    );

    await control.disponiAccredito(prenotazioneId, partitaId);

    expect(gateway.richiesteAccredito, [prenotazioneId]);
  });

  test('consultaAccreditiRestituisceSoloGliAccreditiDelGestore', () async {
    // Preparazione: sono presenti accrediti di due gestori.
    // Esito atteso: la consultazione restituisce solo quelli del Gestore richiesto.
    transazioni = InMemoryTransazioneRepository(
      transazioni: [
        Transazione(
          id: 'accredito-1',
          prenotazioneId: prenotazioneId,
          gestoreCampoId: 'gestore-1',
          tipo: TipoTransazione.accredito,
          importo: 57,
          stato: StatoTransazione.completata,
          riferimentoEsterno: 'evt-accredito-1',
        ),
        Transazione(
          id: 'accredito-2',
          prenotazioneId: 'prenotazione-2',
          gestoreCampoId: 'gestore-2',
          tipo: TipoTransazione.accredito,
          importo: 57,
          stato: StatoTransazione.completata,
          riferimentoEsterno: 'evt-accredito-2',
        ),
      ],
    );
    control = GestioneTransazioniControl(
      transazioneRepository: transazioni,
      quotaRepository: quote,
      gatewayPagamenti: gateway,
    );

    final accrediti = await control.consultaAccrediti('gestore-1');

    expect(accrediti.map((accredito) => accredito.id), {'accredito-1'});
  });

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
