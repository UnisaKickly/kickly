import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/partite/domain/partecipazione.dart';
import 'package:kickly/features/partite/domain/partecipazione_repository.dart';
import 'package:kickly/features/partite/domain/partita.dart';
import 'package:kickly/features/partite/domain/partita_repository.dart';
import 'package:kickly/features/voto_notifiche/domain/votazione_mvp.dart';
import 'package:kickly/features/voto_notifiche/domain/votazione_mvp_repository.dart';
import 'package:kickly/features/voto_notifiche/domain/voto_mvp_control.dart';
import 'package:mocktail/mocktail.dart';

/// Mocktail del repository partita, senza accesso a servizi reali.
class _PartitaRepositoryFinto extends Mock implements PartitaRepository {}

/// Mocktail del repository partecipazioni, senza accesso a servizi reali.
class _PartecipazioneRepositoryFinto extends Mock
    implements PartecipazioneRepository {}

/// Mocktail del repository voti, senza accesso a servizi reali.
class _VotazioneMVPRepositoryFinto extends Mock
    implements VotazioneMVPRepository {}

/// Verifica le regole applicative di VotoMVPControl per RF_POS_1.
void main() {
  const partitaId = 'partita-1';
  const votazioneId = 'votazione-1';
  const votanteId = 'giocatore-1';
  const votatoId = 'giocatore-2';
  const altroGiocatoreId = 'giocatore-3';

  late _PartitaRepositoryFinto partitaRepository;
  late _PartecipazioneRepositoryFinto partecipazioneRepository;
  late _VotazioneMVPRepositoryFinto votazioneMVPRepository;
  late VotoMVPControl control;
  late Map<String, String> preferenze;

  /// Crea una partita fittizia nello stato indicato.
  Partita partita({String stato = StatoPartita.conclusa}) => Partita(
    id: partitaId,
    giocatoreId: 'organizzatore-1',
    dataOra: DateTime.utc(2026, 12, 1, 20),
    tipologia: TipologiaPartita.cinqueVsCinque,
    privacy: PrivacyPartita.pubblica,
    numPartecipantiRichiesti: 10,
    stato: stato,
  );

  /// Crea la votazione fittizia con stato e scadenza configurabili.
  VotazioneMVP votazione({
    String stato = StatoVotazione.aperta,
    DateTime? scadenza,
  }) => VotazioneMVP(
    id: votazioneId,
    partitaId: partitaId,
    statoVotazione: stato,
    scadenza: scadenza ?? DateTime.now().add(const Duration(hours: 12)),
  );

  /// Crea una partecipazione confermata fittizia.
  Partecipazione partecipazione(String giocatoreId) => Partecipazione(
    id: 'partecipazione-$giocatoreId',
    giocatoreId: giocatoreId,
    partitaId: partitaId,
    rispostaStato: RispostaStato.confermata,
    dataRisposta: DateTime.utc(2026, 12, 1, 19),
    golPartita: 0,
    assistPartita: 0,
  );

  /// Elenco dei tre partecipanti usati negli scenari.
  List<Partecipazione> partecipazioni() => [
    partecipazione(votanteId),
    partecipazione(votatoId),
    partecipazione(altroGiocatoreId),
  ];

  /// Predispone il mock della partita nello stato dato.
  void preparaPartitaConclusa({String stato = StatoPartita.conclusa}) {
    when(() => partitaRepository.findById(partitaId))
        .thenAnswer((_) async => partita(stato: stato));
  }

  /// Predispone il mock della votazione con lo stato dato.
  void preparaVotazione({
    String stato = StatoVotazione.aperta,
    DateTime? scadenza,
  }) {
    when(() => votazioneMVPRepository.findByPartita(partitaId))
        .thenAnswer((_) async => votazione(stato: stato, scadenza: scadenza));
  }

  /// Predispone il mock con le partecipazioni specificate o quelle predefinite.
  void preparaPartecipazioni([List<Partecipazione>? elenco]) {
    when(() => partecipazioneRepository.findByPartita(partitaId))
        .thenAnswer((_) async => elenco ?? partecipazioni());
  }

  setUp(() {
    partitaRepository = _PartitaRepositoryFinto();
    partecipazioneRepository = _PartecipazioneRepositoryFinto();
    votazioneMVPRepository = _VotazioneMVPRepositoryFinto();
    preferenze = {};
    control = VotoMVPControl(
      partitaRepository: partitaRepository,
      partecipazioneRepository: partecipazioneRepository,
      votazioneMVPRepository: votazioneMVPRepository,
    );

    when(() => votazioneMVPRepository.findPreferenzaVotato(any(), any()))
        .thenAnswer((invocation) async {
          final giocatoreId = invocation.positionalArguments[1] as String;
          return preferenze[giocatoreId];
        });
    when(() => votazioneMVPRepository.registraPreferenza(any(), any(), any()))
        .thenAnswer((invocation) async {
          final votante = invocation.positionalArguments[1] as String;
          final votato = invocation.positionalArguments[2] as String;
          preferenze[votante] = votato;
        });
  });

  group('VotoMVPControl (RF_POS_1)', () {
    test('tc_4_1_1_errore_connessione_all_accesso_non_registra_voti', () async {
      // Preparazione: rete assente durante l'accesso al dettaglio della
      // partita conclusa; la lettura partita fallisce con errore di rete.
      // Esito atteso: l'errore viene notificato e nessun voto e' registrato
      // (TCS, UC_MVP_1 errore 1.1).
      when(() => partitaRepository.findById(partitaId))
          .thenThrow(AppException.network());

      await expectLater(
        control.caricaGiocatoriVotabili(partitaId, votanteId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'network',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_2_partita_non_conclusa_voto_non_disponibile', () async {
      // Preparazione: il votante partecipa, ma la partita e' ancora
      // "Confermata".
      // Esito atteso: la partita non e' conclusa, il comando non e'
      // disponibile e nessun voto viene registrato (TCS RF_POS_1).
      preparaPartitaConclusa(stato: StatoPartita.confermata);

      await expectLater(
        control.caricaGiocatoriVotabili(partitaId, votanteId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'partita_non_conclusa',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_3_votante_non_partecipante_voto_non_disponibile', () async {
      // Preparazione: partita conclusa, ma il votante non ha una
      // partecipazione confermata.
      // Esito atteso: il giocatore non partecipante non puo' votare e nessun
      // voto viene registrato (TCS RF_POS_1).
      preparaPartitaConclusa();
      preparaVotazione();
      preparaPartecipazioni([partecipazione(votatoId)]);

      await expectLater(
        control.caricaGiocatoriVotabili(partitaId, votanteId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'giocatore_non_partecipante',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_4_votazione_chiusa_voto_non_disponibile', () async {
      // Preparazione: partita conclusa e partecipante, ma votazione chiusa.
      // Esito atteso: il voto non e' consentito fuori dalla finestra e nessun
      // voto viene registrato (TCS, UI_MVP_1).
      preparaPartitaConclusa();
      preparaVotazione(stato: StatoVotazione.chiusa);
      preparaPartecipazioni();

      await expectLater(
        control.caricaGiocatoriVotabili(partitaId, votanteId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'votazione_chiusa',
          ),
        ),
      );

      // Preparazione: la votazione risulta ancora aperta, ma la sua scadenza
      // delle 24 ore e' gia' passata.
      // Esito atteso: la finestra scaduta rende il voto non disponibile.
      preparaVotazione(
        scadenza: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      await expectLater(
        control.caricaGiocatoriVotabili(partitaId, votanteId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'votazione_chiusa',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_5_voto_gia_espresso_secondo_voto_rifiutato', () async {
      // Preparazione: il votante ha gia' salvato una preferenza per Luca
      // Bianchi e tenta un secondo voto per Marco Rossi.
      // Esito atteso: la preferenza precedente resta invariata e il nuovo
      // voto e' rifiutato (TCS, UC_MVP_1 flusso 3.1).
      preparaPartitaConclusa();
      preparaVotazione();
      preparaPartecipazioni();
      preferenze[votanteId] = votatoId;

      await expectLater(
        control.votaMVP(partitaId, votanteId, altroGiocatoreId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'voto_gia_espresso',
          ),
        ),
      );

      expect(preferenze[votanteId], votatoId);
      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_6_nessun_giocatore_selezionato_voto_non_registrato', () async {
      // Preparazione: partita e votazione valide, ma nessun giocatore e'
      // selezionato al momento della conferma.
      // Esito atteso: la conferma non e' consentita e nessun voto viene
      // registrato (TCS RF_POS_1).
      await expectLater(
        control.votaMVP(partitaId, votanteId, null),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'giocatore_non_selezionato',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_7_autovoto_rifiutato', () async {
      // Preparazione: il votante seleziona se stesso tra i giocatori da
      // votare.
      // Esito atteso: il nome del votante non compare tra i votabili e
      // l'autovoto non e' registrato (D14, TCS UI_MVP_1/UI_MVP_2).
      preparaPartitaConclusa();
      preparaVotazione();
      preparaPartecipazioni();

      final votabili = await control.caricaGiocatoriVotabili(
        partitaId,
        votanteId,
      );
      expect(
        votabili.map((partecipazione) => partecipazione.giocatoreId),
        isNot(contains(votanteId)),
      );
      await expectLater(
        control.votaMVP(partitaId, votanteId, votanteId),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'autovoto_non_ammesso',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test('tc_4_1_8_votato_non_partecipante_voto_non_registrato', () async {
      // Preparazione: un partecipante seleziona Paolo Verdi, che non ha
      // partecipato alla partita.
      // Esito atteso: il giocatore non compare tra i votabili e il voto non
      // viene registrato (TCS, UC_MVP_1 passo 2).
      preparaPartitaConclusa();
      preparaVotazione();
      preparaPartecipazioni();

      await expectLater(
        control.votaMVP(partitaId, votanteId, 'giocatore-non-partecipante'),
        throwsA(
          isA<AppException>().having(
            (errore) => errore.code,
            'code',
            'giocatore_non_partecipante',
          ),
        ),
      );

      verifyNever(
        () => votazioneMVPRepository.registraPreferenza(any(), any(), any()),
      );
    });

    test(
      'tc_4_1_9_errore_connessione_alla_conferma_non_registra_voto',
      () async {
        // Preparazione: voto valido selezionato, ma la rete cade durante il
        // salvataggio sul server.
        // Esito atteso: viene notificato l'errore di connessione, il voto non
        // e' registrato e viene richiesto di riprovare (TCS, UC_MVP_1 errore 4.1).
        preparaPartitaConclusa();
        preparaVotazione();
        preparaPartecipazioni();
        when(
          () => votazioneMVPRepository.registraPreferenza(
            votazioneId,
            votanteId,
            votatoId,
          ),
        ).thenThrow(AppException.network());

        await expectLater(
          control.votaMVP(partitaId, votanteId, votatoId),
          throwsA(
            isA<AppException>().having(
              (errore) => errore.code,
              'code',
              'network',
            ),
          ),
        );

        expect(preferenze, isEmpty);
        verify(
          () => votazioneMVPRepository.registraPreferenza(
            votazioneId,
            votanteId,
            votatoId,
          ),
        ).called(1);
      },
    );

    test('tc_4_1_10_voto_registrato_conteggio_aggiornato', () async {
      // Preparazione: partita conclusa, votazione aperta e voto di Luca
      // Bianchi non ancora espresso; la rete e' attiva.
      // Esito atteso: il voto viene salvato, il conteggio di Luca aumenta e
      // il Control restituisce la conferma applicativa (TCS, UC_MVP_1 passi 5-6).
      preparaPartitaConclusa();
      preparaVotazione();
      preparaPartecipazioni();

      await control.votaMVP(partitaId, votanteId, votatoId);

      final conteggi = await control.caricaConteggioVoti(partitaId);

      expect(preferenze[votanteId], votatoId);
      expect(conteggi[votatoId], 1);
      expect(conteggi[votanteId], 0);
      expect(conteggi[altroGiocatoreId], 0);
      verify(
        () => votazioneMVPRepository.registraPreferenza(
          votazioneId,
          votanteId,
          votatoId,
        ),
      ).called(1);
    });
  });
}
