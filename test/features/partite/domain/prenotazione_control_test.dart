// Test di PrenotazioneControl (KCK-313): verifica e prenotazione dello slot
// del campo per UC_PAR_1 (passo 2, passo 5, A1, E1).
//
// Non ci sono test case nuovi: ogni test e' una VARIANTE di un test case di
// C12_TCS.md §1.3.1, con il nome che inizia con l'id del TC e un commento che
// dice di quale scelta del Test Plan (C12_TP.md §11.3.1) e' variante:
// verifica dello slot, orari del campo, alternative e 23P01 -> TC_3.1_6
// (DC2); rete -> TC_3.1_7 (CN2); costruzione della Prenotazione -> TC_3.1_8.
// L'interpretazione degli orari e' privata e si prova solo tramite
// verificaSlot (decisione dei PM). Gli esiti vengono da UC_PAR_1, D24, D25 e
// dalle decisioni dei PM su KCK-313 (C, G, passo di 30 minuti), non dal
// codice.
//
// Repository mock mocktail; GestioneCampiControl reale. Date LOCALI e
// orologio fisso; intervalli e limiti UTC attesi calcolati con .toUtc().
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/partite/domain/partita.dart';
import 'package:kickly/features/partite/domain/prenotazione.dart';
import 'package:kickly/features/partite/domain/prenotazione_control.dart';
import 'package:kickly/features/partite/domain/prenotazione_repository.dart';
import 'package:kickly/features/strutture/domain/campo_repository.dart';
import 'package:kickly/features/strutture/domain/gestione_campi_control.dart';
import 'package:mocktail/mocktail.dart';

class MockPrenotazioneRepository extends Mock
    implements PrenotazioneRepository {}

class MockCampoRepository extends Mock implements CampoRepository {}

void main() {
  // "Adesso" dei test: mercoledi' 02/12/2026 12:00, ora locale.
  final adesso = DateTime(2026, 12, 2, 12);
  // Campo Milone Sarno della TCS (id fittizio).
  const campoId = '20200000-0000-4000-8000-000000000301';

  late MockPrenotazioneRepository prenotazioneRepository;
  late MockCampoRepository campoRepository;
  late PrenotazioneControl control;

  setUpAll(() {
    registerFallbackValue(
      Partita(
        id: '',
        giocatoreId: '',
        dataOra: DateTime(2026),
        tipologia: '',
        privacy: '',
        numPartecipantiRichiesti: 0,
        stato: '',
      ),
    );
    registerFallbackValue(
      const Prenotazione(
        id: '',
        partitaId: '',
        campoId: '',
        intervallo: '',
        statoBlocco: '',
        costoConcordato: 0,
        quotaIndividuale: 0,
        commissione: 0,
        nettoGestore: 0,
      ),
    );
  });

  setUp(() {
    prenotazioneRepository = MockPrenotazioneRepository();
    campoRepository = MockCampoRepository();
    control = PrenotazioneControl(
      prenotazioneRepository: prenotazioneRepository,
      gestioneCampiControl: GestioneCampiControl(
        campoRepository: campoRepository,
      ),
      orologio: () => adesso,
    );
  });

  /// Scrive come 'AAAA-MM-GGTHH:MM' l'istante UTC di una data LOCALE.
  String utc(DateTime locale) {
    final u = locale.toUtc();
    String due(int n) => n.toString().padLeft(2, '0');
    return '${u.year}-${due(u.month)}-${due(u.day)}T${due(u.hour)}:'
        '${due(u.minute)}';
  }

  /// Intervallo UTC dello slot da [inizio] a [fine] (date locali).
  String intervallo(DateTime inizio, DateTime fine) {
    return '${utc(inizio)}/${utc(fine)}';
  }

  /// Il campo ha gli [orari] indicati e gli slot [occupati] (UTC).
  void campoCon(String? orari, {List<String> occupati = const []}) {
    when(() => campoRepository.getDisponibilita(campoId))
        .thenAnswer((_) async => orari);
    when(() => prenotazioneRepository.findSlotOccupati(any(), any(), any()))
        .thenAnswer((_) async => occupati);
  }

  /// Slot non disponibile con esattamente le [alternative] indicate.
  Matcher nonDisponibile(List<DateTime> alternative) {
    return throwsA(
      isA<SlotNonDisponibileException>().having(
        (e) => e.slotAlternativi,
        'slotAlternativi',
        alternative,
      ),
    );
  }

  /// Partita da prenotare il 15/12/2026 alle 20:00 (input della TCS).
  Partita partita(DateTime dataOra) {
    return Partita(
      id: '',
      giocatoreId: '3c9e5f10-0000-4000-8000-000000000001',
      dataOra: dataOra,
      tipologia: TipologiaPartita.cinqueVsCinque,
      privacy: PrivacyPartita.pubblica,
      numPartecipantiRichiesti: 10,
      stato: StatoPartita.aperta,
    );
  }

  group('TC_3.1_6 verificaSlot: slot non disponibile (DC2)', () {
    test(
      'tc_3_1_6_slotSovrapposto_nonDisponibileConAlternativeVicine',
      () async {
        // Variante di TC_3.1_6, scelta DC2 "slot gia' occupato": lo slot
        // occupato 19:30-20:30 si sovrappone in parte a quello chiesto
        // (20:00-21:00, 15/12/2026).
        // Esito atteso (A1, decisione G, passo di 30 minuti): non disponibile;
        // alternative 20:30 (30 min), 21:00 (60 min), 18:30 (90 min). 19:00 e
        // 19:30 si sovrappongono allo slot occupato. La giornata si legge con
        // una sola chiamata, con i limiti locali convertiti in UTC.
        campoCon(
          'lun-dom 09:00-23:00',
          occupati: [
            intervallo(
              DateTime(2026, 12, 15, 19, 30),
              DateTime(2026, 12, 15, 20, 30),
            ),
          ],
        );

        await expectLater(
          control.verificaSlot(campoId, DateTime(2026, 12, 15, 20)),
          nonDisponibile([
            DateTime(2026, 12, 15, 20, 30),
            DateTime(2026, 12, 15, 21),
            DateTime(2026, 12, 15, 18, 30),
          ]),
        );
        verify(
          () => prenotazioneRepository.findSlotOccupati(
            campoId,
            DateTime(2026, 12, 15).toUtc(),
            DateTime(2026, 12, 16).toUtc(),
          ),
        ).called(1);
      },
    );

    test('tc_3_1_6_slotConsecutivi_slotDisponibile', () async {
      // Variante di TC_3.1_6, confine della scelta DC2: gli slot occupati
      // 19:00-20:00 e 21:00-22:00 sono solo consecutivi a quello chiesto
      // (20:00-21:00). Intervalli semiaperti come nel vincolo del database
      // (D24).
      // Esito atteso: lo slot e' disponibile, nessuna eccezione.
      campoCon(
        'lun-dom 09:00-23:00',
        occupati: [
          intervallo(DateTime(2026, 12, 15, 19), DateTime(2026, 12, 15, 20)),
          intervallo(DateTime(2026, 12, 15, 21), DateTime(2026, 12, 15, 22)),
        ],
      );

      await expectLater(
        control.verificaSlot(campoId, DateTime(2026, 12, 15, 20)),
        completes,
      );
    });

    test('tc_3_1_6_primaDellApertura_nonDisponibileConAlternative', () async {
      // Variante di TC_3.1_6, scelta DC2 "struttura non disponibile": lo
      // slot chiesto (08:30) inizia prima dell'apertura del campo (09:00).
      // Esito atteso: non disponibile; alternative 09:00, 09:30, 10:00.
      campoCon('lun-dom 09:00-23:00');

      await expectLater(
        control.verificaSlot(campoId, DateTime(2026, 12, 15, 8, 30)),
        nonDisponibile([
          DateTime(2026, 12, 15, 9),
          DateTime(2026, 12, 15, 9, 30),
          DateTime(2026, 12, 15, 10),
        ]),
      );
    });

    test(
      'tc_3_1_6_finisceDopoLaChiusura_nonDisponibileConAlternative',
      () async {
        // Variante di TC_3.1_6, scelta DC2 "struttura non disponibile": lo
        // slot chiesto 22:30-23:30 finisce dopo la chiusura (23:00).
        // Esito atteso: non disponibile; alternative 22:00, 21:30, 21:00
        // (l'ultimo inizio ammesso e' chiusura - 1 ora).
        campoCon('lun-dom 09:00-23:00');

        await expectLater(
          control.verificaSlot(campoId, DateTime(2026, 12, 15, 22, 30)),
          nonDisponibile([
            DateTime(2026, 12, 15, 22),
            DateTime(2026, 12, 15, 21, 30),
            DateTime(2026, 12, 15, 21),
          ]),
        );
      },
    );

    test('tc_3_1_6_giornoFuoriOrari_nonDisponibileSenzaAlternative', () async {
      // Variante di TC_3.1_6, scelta DC2 "struttura non disponibile": il
      // campo e' aperto lun-ven e si chiede sabato 19/12/2026 alle 20:00.
      // Esito atteso: non disponibile, nessuna alternativa nella stessa
      // giornata e nessuna lettura degli slot occupati.
      campoCon('lun-ven 09:00-23:00');

      await expectLater(
        control.verificaSlot(campoId, DateTime(2026, 12, 19, 20)),
        nonDisponibile([]),
      );
      verifyNever(
        () => prenotazioneRepository.findSlotOccupati(any(), any(), any()),
      );
    });

    test('tc_3_1_6_giorniFeriali_slotNelGiornoAmmessoDisponibile', () async {
      // Variante di TC_3.1_6, confine della scelta DC2: intervallo di giorni
      // "lun-ven" (decisione G) e richiesta di martedi' 15/12/2026 20:00.
      // Esito atteso: lo slot e' disponibile.
      campoCon('lun-ven 18:00-22:00');

      await expectLater(
        control.verificaSlot(campoId, DateTime(2026, 12, 15, 20)),
        completes,
      );
    });

    test('tc_3_1_6_orariNonInterpretabili_nonDisponibile', () async {
      // Variante di TC_3.1_6, scelta DC2 "struttura non disponibile": gli
      // orari del campo non sono nel formato "giorno-giorno HH:MM-HH:MM" con
      // una sola fascia (decisione G e correzione dei PM: niente giro di
      // settimana, niente 24:00).
      // Esito atteso: per ogni formato lo slot non e' disponibile, senza
      // alternative e senza leggere gli slot occupati.
      const formatiNonValidi = [
        'ven-lun 09:00-23:00',
        'lun-dom 09:00-24:00',
        'lun-dom 23:00-09:00',
        'lun-dom 09:00-12:00, 15:00-23:00',
        'lun 09:00-23:00',
        '2026-11-20T18:00/2026-11-20T19:00',
        '',
      ];
      for (final orari in formatiNonValidi) {
        campoCon(orari);
        await expectLater(
          control.verificaSlot(campoId, DateTime(2026, 12, 15, 20)),
          nonDisponibile([]),
          reason: orari,
        );
      }
      verifyNever(
        () => prenotazioneRepository.findSlotOccupati(any(), any(), any()),
      );
    });

    test('tc_3_1_6_campoInesistente_nonDisponibile', () async {
      // Variante di TC_3.1_6, scelta DC2 "struttura non disponibile": il
      // campo non esiste piu' (getDisponibilita restituisce null).
      // Esito atteso: non disponibile, senza alternative.
      campoCon(null);

      await expectLater(
        control.verificaSlot(campoId, DateTime(2026, 12, 15, 20)),
        nonDisponibile([]),
      );
    });

    test('tc_3_1_6_alternative_escluseQuelleSenzaAnticipoMinimo', () async {
      // Variante di TC_3.1_6, scelta DC2 "slot gia' occupato", sulle
      // alternative di A1: oggi (02/12/2026, ore 12:00) lo slot 16:00-17:00
      // e' occupato.
      // Esito atteso (decisioni E e G): alternative 15:00, 17:00, 17:30.
      // 14:30 e prima sono escluse perche' mancano meno di 3 ore; 15:30 e
      // 16:30 si sovrappongono allo slot occupato; al massimo 3 alternative.
      campoCon(
        'lun-dom 09:00-23:00',
        occupati: [
          intervallo(DateTime(2026, 12, 2, 16), DateTime(2026, 12, 2, 17)),
        ],
      );

      await expectLater(
        control.verificaSlot(campoId, DateTime(2026, 12, 2, 16)),
        nonDisponibile([
          DateTime(2026, 12, 2, 15),
          DateTime(2026, 12, 2, 17),
          DateTime(2026, 12, 2, 17, 30),
        ]),
      );
    });
  });

  group('TC_3.1_6 prenotaSlot: slot preso nel frattempo (DC2)', () {
    test(
      'tc_3_1_6_slotPresoAllaConferma_nonDisponibileConAlternative',
      () async {
        // Variante di TC_3.1_6, scelta DC2 "slot gia' occupato": tra
        // riepilogo e conferma un altro utente prende lo slot e
        // creaPartitaConSlot risponde con il codice '23P01' (D24).
        // Esito atteso (A1): non disponibile, con le alternative ricalcolate
        // sulla giornata (19:00, 21:00, 18:30).
        final dataOra = DateTime(2026, 12, 15, 20);
        campoCon(
          'lun-dom 09:00-23:00',
          occupati: [intervallo(dataOra, DateTime(2026, 12, 15, 21))],
        );
        when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
            .thenThrow(
              AppException.database(message: 'Slot occupato', code: '23P01'),
            );

        await expectLater(
          control.prenotaSlot(partita(dataOra), campoId),
          nonDisponibile([
            DateTime(2026, 12, 15, 19),
            DateTime(2026, 12, 15, 21),
            DateTime(2026, 12, 15, 18, 30),
          ]),
        );
      },
    );

    test('tc_3_1_6_slotPresoEAlternativeNonLeggibili_nonDisponibileSenzaAlternative', () async {
      // Variante di TC_3.1_6, scelta DC2 "slot gia' occupato": '23P01' da
      // creaPartitaConSlot e anche la lettura degli slot occupati per le
      // alternative fallisce.
      // Esito atteso (correzione dei PM): non disponibile con lista di
      // alternative vuota.
      campoCon('lun-dom 09:00-23:00');
      when(() => prenotazioneRepository.findSlotOccupati(any(), any(), any()))
          .thenThrow(AppException.network());
      when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
          .thenThrow(
            AppException.database(message: 'Slot occupato', code: '23P01'),
          );

      await expectLater(
        control.prenotaSlot(partita(DateTime(2026, 12, 15, 20)), campoId),
        nonDisponibile([]),
      );
    });
  });

  group('TC_3.1_7 prenotaSlot: errore di connessione (CN2)', () {
    test(
      'tc_3_1_7_reteAssente_creazioneNonRiuscitaConErroreOriginale',
      () async {
        // Variante di TC_3.1_7: creaPartitaConSlot non raggiunge il server.
        // Esito atteso (UC_PAR_1 E1): CreazionePartitaNonRiuscitaException
        // con il messaggio che invita a riprovare e l'errore di rete originale
        // conservato; una sola chiamata, quindi niente partita ne' slot.
        final erroreRete = AppException.network();
        when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
            .thenThrow(erroreRete);

        await expectLater(
          control.prenotaSlot(partita(DateTime(2026, 12, 15, 20)), campoId),
          throwsA(
            isA<CreazionePartitaNonRiuscitaException>()
                .having(
                  (e) => e.message,
                  'message',
                  'Impossibile contattare il server. Riprova.',
                )
                .having(
                  (e) => e.originalError,
                  'originalError',
                  same(erroreRete),
                ),
          ),
        );
        verify(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
            .called(1);
        verifyNoMoreInteractions(prenotazioneRepository);
      },
    );
  });

  group('TC_3.1_8 prenotaSlot: prenotazione dello slot (caso corretto)', () {
    test('tc_3_1_8_slotLibero_prenotazioneBloccataConIntervalloUtc', () async {
      // Variante di TC_3.1_8 (caso corretto): prenotazione dello slot delle
      // 20:00 del 15/12/2026 al Campo Milone Sarno.
      // Esito atteso (decisione C, regola 4, D24): una sola chiamata
      // creaPartitaConSlot con la Partita ricevuta e una Prenotazione
      // "bloccato" sul campo con l'intervallo di un'ora in UTC; il Control
      // restituisce le righe salvate dal database.
      final dataOra = DateTime(2026, 12, 15, 20);
      final daPrenotare = partita(dataOra);
      late Prenotazione salvata;
      when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
          .thenAnswer((invocation) async {
            final p = invocation.positionalArguments[1] as Prenotazione;
            salvata = Prenotazione(
              id: 'prenotazione-salvata',
              partitaId: 'partita-salvata',
              campoId: p.campoId,
              intervallo: p.intervallo,
              statoBlocco: p.statoBlocco,
              scadenzaBlocco: dataOra.subtract(const Duration(hours: 24)),
              costoConcordato: 60,
              quotaIndividuale: 6,
              commissione: 3,
              nettoGestore: 57,
            );
            return (
              partita: invocation.positionalArguments[0] as Partita,
              prenotazione: salvata,
            );
          });

      final esito = await control.prenotaSlot(daPrenotare, campoId);

      final argomenti = verify(
        () => prenotazioneRepository.creaPartitaConSlot(
          captureAny(),
          captureAny(),
        ),
      ).captured;
      expect(argomenti[0], same(daPrenotare));
      final prenotazione = argomenti[1] as Prenotazione;
      expect(prenotazione.campoId, campoId);
      expect(
        prenotazione.intervallo,
        intervallo(dataOra, DateTime(2026, 12, 15, 21)),
      );
      expect(prenotazione.statoBlocco, StatoBlocco.bloccato);
      expect(esito.prenotazione, same(salvata));
      verifyNoMoreInteractions(prenotazioneRepository);
    });
  });

  group('errori del repository non previsti dal caso d\'uso', () {
    test('prenotaSlot rilancia invariati gli altri errori', () async {
      // Non e' una variante di un TC: nessun test case della TCS prevede un
      // errore del database diverso da slot occupato o rete. Il Control non
      // lo traduce (piano approvato): l'errore arriva alla GUI invariato.
      final errore = AppException.database(
        message: 'Vincolo violato',
        code: '23514',
      );
      when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
          .thenThrow(errore);

      await expectLater(
        control.prenotaSlot(partita(DateTime(2026, 12, 15, 20)), campoId),
        throwsA(same(errore)),
      );
    });
  });
}
