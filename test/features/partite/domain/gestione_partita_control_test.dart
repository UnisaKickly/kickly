// Test di GestionePartitaControl (KCK-313): creazione della partita, RF_PAR_1,
// UC_PAR_1.
//
// Un test per ogni test case di C12_TCS.md §1.3.1 (TC_3.1_1..9). I casi in
// piu' sono VARIANTI di un test case esistente: il nome inizia con l'id del TC
// e un commento dice di quale scelta [error] del Test Plan (C12_TP.md §11.3.1)
// sono variante. Gli esiti attesi vengono dall'oracolo della TCS, da UC_PAR_1,
// da D7 e D25 di DECISIONI_RAD.md e dalle decisioni dei PM su KCK-313, non
// dal codice.
//
// TC_3.1_1..5 si fermano alla validazione dei parametri; TC_3.1_6..9
// percorrono l'intero flusso richiediRiepilogo -> finalizzaCreazione. I
// Repository sono mock mocktail (nessun accesso a DB o
// Supabase); i Control sono reali. Le date sono LOCALI, come le inserisce
// l'utente, e l'orologio e' fisso: i test passano con qualsiasi fuso orario.
// Intervalli e limiti UTC attesi si calcolano da date locali con .toUtc().
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/partite/domain/gestione_partita_control.dart';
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
  // "Adesso" dei test: 02/12/2026 12:00, ora locale.
  final adesso = DateTime(2026, 12, 2, 12);
  // Campo Milone Sarno della TCS (id fittizio).
  const campoMiloneSarno = '20200000-0000-4000-8000-000000000301';

  late MockPrenotazioneRepository prenotazioneRepository;
  late MockCampoRepository campoRepository;
  late GestionePartitaControl control;

  setUp(() {
    prenotazioneRepository = MockPrenotazioneRepository();
    campoRepository = MockCampoRepository();
    final gestioneCampiControl = GestioneCampiControl(
      campoRepository: campoRepository,
    );
    control = GestionePartitaControl(
      prenotazioneControl: PrenotazioneControl(
        prenotazioneRepository: prenotazioneRepository,
        gestioneCampiControl: gestioneCampiControl,
      ),
      gestioneCampiControl: gestioneCampiControl,
      orologio: () => adesso,
    );
  });

  /// Chiede il riepilogo con gli input comuni della TCS (15/12/2026 20:00,
  /// Campo Milone Sarno, 5vs5, 10 partecipanti, Pubblica); ogni test cambia
  /// solo il parametro che gli serve. [senzaData], [senzaCampo] e
  /// [senzaTipologia] simulano il campo del form lasciato vuoto.
  Future<void> richiedi({
    DateTime? dataOra,
    bool senzaData = false,
    bool senzaCampo = false,
    String tipologia = '5vs5',
    bool senzaTipologia = false,
    int numPartecipantiRichiesti = 10,
  }) {
    return control.richiediRiepilogo(
      dataOra: senzaData ? null : (dataOra ?? DateTime(2026, 12, 15, 20)),
      campoId: senzaCampo ? null : campoMiloneSarno,
      tipologia: senzaTipologia ? null : tipologia,
      numPartecipantiRichiesti: numPartecipantiRichiesti,
      privacy: 'pubblica',
    );
  }

  /// Errore atteso sul campo [campo] del form con il messaggio [messaggio].
  Matcher erroreSulCampo(String campo, String messaggio) {
    return throwsA(
      isA<ParametriPartitaNonValidiException>()
          .having((e) => e.campo, 'campo', campo)
          .having((e) => e.message, 'message', messaggio),
    );
  }

  /// D7: con parametri non validi il sistema non verifica lo slot e non
  /// crea nulla, quindi nessuna chiamata ai repository.
  void verificaNessunAccessoAiRepository() {
    verifyZeroInteractions(prenotazioneRepository);
    verifyZeroInteractions(campoRepository);
  }

  group('TC_3.1_1 data e ora non valide (DT2)', () {
    test('tc_3_1_1_dataPassata_bloccaCreazioneSenzaPrenotare', () async {
      // Preparazione: Giocatore sul form, connessione attiva, slot libero.
      // Input: 10/11/2026 19:00 (passata rispetto al 02/12/2026), Campo
      // Milone Sarno, 5vs5, 10, Pubblica.
      // Esito atteso (TCS): errato; la creazione e' bloccata, nessuno slot
      // prenotato, messaggio che invita a scegliere data e orario futuri.
      await expectLater(
        richiedi(dataOra: DateTime(2026, 11, 10, 19)),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoDataOra,
          'Seleziona una data e un orario futuri validi.',
        ),
      );
      verificaNessunAccessoAiRepository();
    });

    test('tc_3_1_1_anticipoMinoreDiTreOre_bloccaCreazione', () async {
      // Variante di TC_3.1_1, scelta DT2 "troppo ravvicinata" del Test
      // Plan: anticipo minimo di 3 ore (decisione E dei PM su KCK-313).
      // Input: 02/12/2026 14:00, cioe' 2 ore dopo "adesso".
      // Esito atteso: errato; creazione bloccata con il messaggio
      // sull'anticipo minimo, nessuno slot verificato o prenotato.
      await expectLater(
        richiedi(dataOra: DateTime(2026, 12, 2, 14)),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoDataOra,
          "La partita va creata almeno 3 ore prima dell'inizio.",
        ),
      );
      verificaNessunAccessoAiRepository();
    });
  });

  group('TC_3.1_2 data e ora mancanti (DT3)', () {
    test('tc_3_1_2_dataMancante_segnalaObbligatorieta', () async {
      // Preparazione: Giocatore sul form, connessione attiva, Campo Milone
      // Sarno selezionabile.
      // Input: data e ora vuote, Campo Milone Sarno, 5vs5, 10, Pubblica.
      // Esito atteso (TCS): errato; il sistema impedisce il salvataggio e
      // segnala che data e ora sono obbligatorie.
      await expectLater(
        richiedi(senzaData: true),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoDataOra,
          'Data e ora della partita sono obbligatorie.',
        ),
      );
      verificaNessunAccessoAiRepository();
    });
  });

  group('TC_3.1_3 struttura sportiva non selezionata (SC2)', () {
    test('tc_3_1_3_campoNonSelezionato_richiedeUnCampo', () async {
      // Preparazione: Giocatore sul form, connessione attiva.
      // Input: 15/12/2026 20:00, nessun campo, 5vs5, 10, Pubblica.
      // Esito atteso (TCS): errato; la partita non viene creata e il
      // sistema chiede di selezionare un campo valido.
      await expectLater(
        richiedi(senzaCampo: true),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoCampo,
          'Seleziona un campo.',
        ),
      );
      verificaNessunAccessoAiRepository();
    });
  });

  group('TC_3.1_4 numero di partecipanti non valido (NP2)', () {
    // Messaggio atteso per la tipologia 5vs5: 2n = 10, massimo 30 (D7,
    // decisione F dei PM).
    const messaggio5vs5 =
        'Il numero di partecipanti deve essere pari, tra 10 e 30 per il 5vs5.';

    test('tc_3_1_4_partecipantiZero_richiedeNumeroCoerente', () async {
      // Preparazione: Giocatore sul form, connessione attiva, slot libero.
      // Input: 15/12/2026 20:00, Campo Milone Sarno, 5vs5, 0, Pubblica.
      // Esito atteso (TCS): errato; procedura bloccata, il sistema chiede
      // un numero positivo e coerente con la tipologia.
      await expectLater(
        richiedi(numPartecipantiRichiesti: 0),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti,
          messaggio5vs5,
        ),
      );
      verificaNessunAccessoAiRepository();
    });

    test('tc_3_1_4_partecipantiDispari_richiedeNumeroCoerente', () async {
      // Variante di TC_3.1_4, scelta NP2 "dispari" del Test Plan.
      // Input: 11 partecipanti per il 5vs5.
      // Esito atteso: errato; procedura bloccata con lo stesso messaggio.
      await expectLater(
        richiedi(numPartecipantiRichiesti: 11),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti,
          messaggio5vs5,
        ),
      );
      verificaNessunAccessoAiRepository();
    });

    test(
      'tc_3_1_4_partecipantiMenoDiDueSquadre_richiedeNumeroCoerente',
      () async {
        // Variante di TC_3.1_4, scelta NP2 "fuori intervallo" del Test Plan:
        // meno dei giocatori in campo della tipologia (D7: meno di 10 per il
        // 5vs5).
        // Input: 8 partecipanti (pari) per il 5vs5.
        // Esito atteso: errato; procedura bloccata con lo stesso messaggio.
        await expectLater(
          richiedi(numPartecipantiRichiesti: 8),
          erroreSulCampo(
            ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti,
            messaggio5vs5,
          ),
        );
        verificaNessunAccessoAiRepository();
      },
    );

    test('tc_3_1_4_partecipantiOltreTrenta_richiedeNumeroCoerente', () async {
      // Variante di TC_3.1_4, scelta NP2 "fuori intervallo" del Test Plan:
      // oltre il massimo di 30 (decisione F dei PM).
      // Input: 32 partecipanti (pari) per il 5vs5.
      // Esito atteso: errato; procedura bloccata con lo stesso messaggio.
      await expectLater(
        richiedi(numPartecipantiRichiesti: 32),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti,
          messaggio5vs5,
        ),
      );
      verificaNessunAccessoAiRepository();
    });
  });

  group('TC_3.1_5 tipologia non selezionata (TP2)', () {
    test('tc_3_1_5_tipologiaNonSelezionata_richiedeUnFormato', () async {
      // Preparazione: Giocatore sul form, connessione attiva, slot libero.
      // Input: 15/12/2026 20:00, Campo Milone Sarno, nessuna tipologia, 10,
      // Pubblica.
      // Esito atteso (TCS): errato; la partita non viene registrata e il
      // sistema invita a scegliere un formato (es. 5vs5, 7vs7, 11vs11).
      await expectLater(
        richiedi(senzaTipologia: true),
        erroreSulCampo(
          ParametriPartitaNonValidiException.campoTipologia,
          'Seleziona una tipologia (es. 5vs5, 7vs7, 11vs11).',
        ),
      );
      verificaNessunAccessoAiRepository();
    });
  });

  group('TC_3.1_8 quota individuale del riepilogo (calcolaQuota)', () {
    test('tc_3_1_8_tariffaSessantaDieciPartecipanti_quotaSeiEuro', () {
      // Variante di TC_3.1_8 (caso corretto), solo il calcolo della quota
      // del riepilogo (UC_PAR_1 passo 3, D25).
      // Input: tariffa del Campo Milone Sarno 60,00 €/ora, slot di 1 ora,
      // 10 partecipanti.
      // Esito atteso (TCS): quota individuale 6,00 €.
      expect(control.calcolaQuota(60.0, 10), 6.00);
    });

    test('tc_3_1_8_divisioneNonEsatta_arrotondaPerEccessoAlCentesimo', () {
      // Variante di TC_3.1_8 (caso corretto): arrotondamento per eccesso al
      // centesimo (D25).
      // Input: tariffa 70,00 €/ora, slot di 1 ora, 12 partecipanti
      // (70 / 12 = 5,8333...).
      // Esito atteso: quota individuale 5,84 €.
      expect(control.calcolaQuota(70.0, 12), 5.84);
    });
  });

  // ---------------------------------------------------------------------
  // Flusso completo: verifica dello slot e creazione atomica.
  // ---------------------------------------------------------------------

  // Organizzatore fittizio.
  const organizzatoreId = '3c9e5f10-0000-4000-8000-000000000001';
  // Lega "Amici del Calcetto" della TCS (id fittizio).
  const legaAmiciDelCalcetto = '3c9e5f10-0000-4000-8000-0000000000c1';
  // Orari del Campo Milone Sarno (formato della decisione G).
  const orariMiloneSarno = 'lun-dom 09:00-23:00';

  /// Scrive come 'AAAA-MM-GGTHH:MM' l'istante UTC di una data LOCALE.
  String utc(DateTime locale) {
    final u = locale.toUtc();
    String due(int n) => n.toString().padLeft(2, '0');
    return '${u.year}-${due(u.month)}-${due(u.day)}T${due(u.hour)}:'
        '${due(u.minute)}';
  }

  /// Intervallo UTC atteso per lo slot di un'ora che inizia a [locale].
  String intervallo(DateTime locale) {
    return '${utc(locale)}/${utc(locale.add(const Duration(hours: 1)))}';
  }

  /// Righe "salvate" che il repository restituisce, con id e importi del
  /// database (trigger di D25: 60,00 € per 1 ora, 10 partecipanti).
  ({Partita partita, Prenotazione prenotazione}) salvate(
    Partita partita,
    Prenotazione prenotazione,
  ) {
    return (
      partita: Partita(
        id: 'partita-salvata',
        giocatoreId: partita.giocatoreId,
        legaId: partita.legaId,
        dataOra: partita.dataOra,
        tipologia: partita.tipologia,
        privacy: partita.privacy,
        numPartecipantiRichiesti: partita.numPartecipantiRichiesti,
        stato: partita.stato,
      ),
      prenotazione: Prenotazione(
        id: 'prenotazione-salvata',
        partitaId: 'partita-salvata',
        campoId: prenotazione.campoId,
        intervallo: prenotazione.intervallo,
        statoBlocco: prenotazione.statoBlocco,
        scadenzaBlocco: partita.dataOra.subtract(const Duration(hours: 24)),
        costoConcordato: 60,
        quotaIndividuale: 6,
        commissione: 3,
        nettoGestore: 57,
      ),
    );
  }

  group('flusso completo con verifica dello slot', () {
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
      // Stesso Control del setUp principale, ma anche PrenotazioneControl
      // ha l'orologio fisso (filtra gli slot alternativi troppo vicini).
      final gestioneCampiControl = GestioneCampiControl(
        campoRepository: campoRepository,
      );
      control = GestionePartitaControl(
        prenotazioneControl: PrenotazioneControl(
          prenotazioneRepository: prenotazioneRepository,
          gestioneCampiControl: gestioneCampiControl,
          orologio: () => adesso,
        ),
        gestioneCampiControl: gestioneCampiControl,
        orologio: () => adesso,
      );
      when(() => campoRepository.getDisponibilita(campoMiloneSarno))
          .thenAnswer((_) async => orariMiloneSarno);
      when(() => campoRepository.getTariffa(campoMiloneSarno))
          .thenAnswer((_) async => 60.0);
      when(() => prenotazioneRepository.findSlotOccupati(any(), any(), any()))
          .thenAnswer((_) async => []);
      when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
          .thenAnswer(
            (invocation) async => salvate(
              invocation.positionalArguments[0] as Partita,
              invocation.positionalArguments[1] as Prenotazione,
            ),
          );
    });

    /// Conferma la creazione con gli input della TCS (5vs5, 10, Pubblica
    /// salvo diversa indicazione).
    Future<({Partita partita, Prenotazione prenotazione})> finalizza({
      required DateTime dataOra,
      String privacy = 'pubblica',
      String? legaId,
    }) {
      return control.finalizzaCreazione(
        dataOra: dataOra,
        campoId: campoMiloneSarno,
        tipologia: '5vs5',
        numPartecipantiRichiesti: 10,
        privacy: privacy,
        legaId: legaId,
        giocatoreId: organizzatoreId,
      );
    }

    group('TC_3.1_6 slot non disponibile (DC2)', () {
      test('tc_3_1_6_slotOccupato_nonCreaEProponeAlternative', () async {
        // Preparazione: Giocatore sul form, connessione attiva; lo slot delle
        // 20:00 del 15/12/2026 al Campo Milone Sarno e' gia' prenotato.
        // Input: 15/12/2026 20:00, Campo Milone Sarno, 5vs5, 10, Pubblica.
        // Esito atteso (TCS, UC_PAR_1 A1): errato; la partita non viene
        // creata, l'utente e' avvisato che la fascia e' occupata e riceve
        // orari alternativi (decisione G: fino a 3, i piu' vicini, a parita'
        // il piu' presto, passo di 30 minuti).
        final chiesto = DateTime(2026, 12, 15, 20);
        when(() => prenotazioneRepository.findSlotOccupati(any(), any(), any()))
            .thenAnswer((_) async => [intervallo(chiesto)]);

        await expectLater(
          richiedi(dataOra: chiesto),
          throwsA(
            isA<SlotNonDisponibileException>().having(
              (e) => e.slotAlternativi,
              'slotAlternativi',
              [
                DateTime(2026, 12, 15, 19),
                DateTime(2026, 12, 15, 21),
                DateTime(2026, 12, 15, 18, 30),
              ],
            ),
          ),
        );
        verify(
          () => prenotazioneRepository.findSlotOccupati(
            campoMiloneSarno,
            DateTime(2026, 12, 15).toUtc(),
            DateTime(2026, 12, 16).toUtc(),
          ),
        ).called(1);
        verifyNever(() => campoRepository.getTariffa(any()));
        verifyNever(
          () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
        );
      });

      test('tc_3_1_6_campoNonPiuDisponibile_nonMostraRiepilogo', () async {
        // Variante di TC_3.1_6, scelta DC2 "struttura non disponibile" del
        // Test Plan: il campo non c'e' piu' quando si legge la tariffa.
        // Esito atteso (UC_PAR_1 A1): slot non disponibile, senza
        // alternative sul campo che non esiste piu'; nessun riepilogo e
        // nessuna partita creata.
        when(() => campoRepository.getTariffa(campoMiloneSarno))
            .thenAnswer((_) async => null);

        await expectLater(
          richiedi(),
          throwsA(
            isA<SlotNonDisponibileException>().having(
              (e) => e.slotAlternativi,
              'slotAlternativi',
              isEmpty,
            ),
          ),
        );
        verifyNever(
          () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
        );
      });
    });

    group('TC_3.1_7 errore di connessione alla conferma (CN2)', () {
      test('tc_3_1_7_erroreConnessione_nonRegistraEInvitaARiprovare', () async {
        // Preparazione: parametri validi su uno slot libero, riepilogo
        // mostrato; prima della conferma la rete verso il server cade.
        // Input: 15/12/2026 20:00, Campo Milone Sarno, 5vs5, 10, Pubblica.
        // Esito atteso (TCS, UC_PAR_1 E1): errato; l'evento non e'
        // registrato e lo slot non e' bloccato (una sola operazione atomica,
        // fallita), notifica che invita a riprovare.
        final erroreRete = AppException.network();
        when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
            .thenThrow(erroreRete);

        await expectLater(
          finalizza(dataOra: DateTime(2026, 12, 15, 20)),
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
        verifyZeroInteractions(campoRepository);
      });
    });

    group('TC_3.1_8 creazione di una partita pubblica (caso corretto)', () {
      test('tc_3_1_8_partitaPubblica_creataApertaConSlotPrenotato', () async {
        // Preparazione: Giocatore sul form, connessione attiva; lo slot delle
        // 20:00 del 15/12/2026 al Campo Milone Sarno (60,00 €) e' libero.
        // Input: 15/12/2026 20:00, Campo Milone Sarno, 5vs5, 10, Pubblica.
        // Esito atteso (TCS): corretto; il riepilogo mostra la quota di
        // 6,00 €; dopo la conferma la partita e' creata con stato "Aperta",
        // l'utente e' l'Organizzatore e lo slot e' prenotato nel calendario
        // del campo.
        final dataOra = DateTime(2026, 12, 15, 20);

        final mostrato = await control.richiediRiepilogo(
          dataOra: dataOra,
          campoId: campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: 'pubblica',
        );
        expect(mostrato.tariffaOraria, 60.0);
        expect(mostrato.quotaIndividuale, 6.00);

        final esito = await finalizza(dataOra: dataOra);

        final argomenti = verify(
          () => prenotazioneRepository.creaPartitaConSlot(
            captureAny(),
            captureAny(),
          ),
        ).captured;
        expect(argomenti, hasLength(2));
        final partita = argomenti[0] as Partita;
        final prenotazione = argomenti[1] as Prenotazione;
        // Stato della Partita passata al repository.
        expect(partita.stato, StatoPartita.aperta);
        expect(partita.giocatoreId, organizzatoreId);
        expect(partita.dataOra, dataOra);
        expect(partita.tipologia, TipologiaPartita.cinqueVsCinque);
        expect(partita.privacy, PrivacyPartita.pubblica);
        expect(partita.legaId, isNull);
        expect(partita.numPartecipantiRichiesti, 10);
        // Stato della Prenotazione passata al repository.
        expect(prenotazione.campoId, campoMiloneSarno);
        expect(prenotazione.intervallo, intervallo(dataOra));
        expect(prenotazione.statoBlocco, StatoBlocco.bloccato);
        // Il Control restituisce le righe salvate dal database.
        expect(esito.partita.id, 'partita-salvata');
        expect(esito.prenotazione.partitaId, 'partita-salvata');
        expect(esito.prenotazione.quotaIndividuale, 6.00);
      });
    });

    group(
      'TC_3.1_9 creazione di una partita privata di lega (caso corretto)',
      () {
        test('tc_3_1_9_partitaPrivataDiLega_creataApertaNonPubblica', () async {
          // Preparazione: Giocatore membro della lega "Amici del Calcetto" sul
          // form, connessione attiva; lo slot delle 20:00 del 16/12/2026 al
          // Campo Milone Sarno (60,00 €) e' libero.
          // Input: 16/12/2026 20:00, Campo Milone Sarno, 5vs5, 10, Privata
          // (lega Amici del Calcetto).
          // Esito atteso (TCS): corretto; quota di 6,00 € nel riepilogo; la
          // partita privata e' creata "Aperta" con l'utente Organizzatore e lo
          // slot prenotato. Che non compaia in bacheca dipende da privacy e
          // lega salvate (findPubbliche e RLS, fuori dal Control): qui si
          // verificano quelle.
          final dataOra = DateTime(2026, 12, 16, 20);

          final mostrato = await control.richiediRiepilogo(
            dataOra: dataOra,
            campoId: campoMiloneSarno,
            tipologia: '5vs5',
            numPartecipantiRichiesti: 10,
            privacy: PrivacyPartita.privata,
            legaId: legaAmiciDelCalcetto,
          );
          expect(mostrato.quotaIndividuale, 6.00);

          final esito = await finalizza(
            dataOra: dataOra,
            privacy: PrivacyPartita.privata,
            legaId: legaAmiciDelCalcetto,
          );

          final argomenti = verify(
            () => prenotazioneRepository.creaPartitaConSlot(
              captureAny(),
              captureAny(),
            ),
          ).captured;
          final partita = argomenti[0] as Partita;
          final prenotazione = argomenti[1] as Prenotazione;
          expect(partita.stato, StatoPartita.aperta);
          expect(partita.giocatoreId, organizzatoreId);
          expect(partita.privacy, PrivacyPartita.privata);
          expect(partita.legaId, legaAmiciDelCalcetto);
          expect(prenotazione.intervallo, intervallo(dataOra));
          expect(prenotazione.statoBlocco, StatoBlocco.bloccato);
          expect(esito.partita.legaId, legaAmiciDelCalcetto);
          expect(esito.partita.privacy, PrivacyPartita.privata);
        });
      },
    );

    group('TC_3.1_1 anticipo minimo ricontrollato alla conferma (DT2)', () {
      test('tc_3_1_1_anticipoScadutoAllaConferma_nonCreaLaPartita', () async {
        // Variante di TC_3.1_1, scelta DT2 "troppo ravvicinata" del Test
        // Plan, sulla conferma (UC_PAR_1 passo 4).
        // Preparazione: alle 12:00 del 02/12/2026 il Giocatore chiede il
        // riepilogo per le 15:30 dello stesso giorno (3 ore e 30 di
        // anticipo): va a buon fine. Conferma alle 12:45, quando mancano 2
        // ore e 45.
        // Esito atteso (decisione E dei PM, D7): la conferma fallisce con
        // ParametriPartitaNonValidiException sul campo "dataOra" e il
        // messaggio sull'anticipo minimo; creaPartitaConSlot non viene
        // chiamata. L'errore arriva come Future fallita.
        var ora = DateTime(2026, 12, 2, 12);
        DateTime orologio() => ora;
        final gestioneCampiControl = GestioneCampiControl(
          campoRepository: campoRepository,
        );
        final controlConOrologio = GestionePartitaControl(
          prenotazioneControl: PrenotazioneControl(
            prenotazioneRepository: prenotazioneRepository,
            gestioneCampiControl: gestioneCampiControl,
            orologio: orologio,
          ),
          gestioneCampiControl: gestioneCampiControl,
          orologio: orologio,
        );
        final dataOra = DateTime(2026, 12, 2, 15, 30);

        final riepilogo = await controlConOrologio.richiediRiepilogo(
          dataOra: dataOra,
          campoId: campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        );
        expect(riepilogo.quotaIndividuale, 6.00);

        ora = DateTime(2026, 12, 2, 12, 45);
        final conferma = controlConOrologio.finalizzaCreazione(
          dataOra: dataOra,
          campoId: campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
          giocatoreId: organizzatoreId,
        );

        await expectLater(
          conferma,
          throwsA(
            isA<ParametriPartitaNonValidiException>()
                .having(
                  (e) => e.campo,
                  'campo',
                  ParametriPartitaNonValidiException.campoDataOra,
                )
                .having(
                  (e) => e.message,
                  'message',
                  "La partita va creata almeno 3 ore prima dell'inizio.",
                ),
          ),
        );
        verifyNever(
          () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
        );
      });
    });

    group('confini delle scelte di TC_3.1_1 e TC_3.1_8', () {
      test('tc_3_1_1_dataUgualeAdesso_bloccaCreazione', () async {
        // Variante di TC_3.1_1, confine della scelta DT2 "data/ora nel
        // passato": la partita inizia esattamente adesso (02/12/2026 12:00).
        // Esito atteso (D7): non e' una data futura; errore sul campo
        // "dataOra" con il messaggio della data passata, nessun repository
        // chiamato.
        await expectLater(
          richiedi(dataOra: adesso),
          erroreSulCampo(
            ParametriPartitaNonValidiException.campoDataOra,
            'Seleziona una data e un orario futuri validi.',
          ),
        );
        verificaNessunAccessoAiRepository();
      });

      test('tc_3_1_8_anticipoEsattamenteTreOre_riepilogoMostrato', () async {
        // Variante di TC_3.1_8, confine tra DT2 "troppo ravvicinata" e DT1
        // "data e ora future valide": la partita inizia esattamente 3 ore
        // dopo adesso (02/12/2026 15:00), slot libero, Campo Milone Sarno
        // (60,00 €), 5vs5, 10 partecipanti, Pubblica.
        // Esito atteso (decisione E, UC_PAR_1 passo 3): anticipo minimo
        // rispettato; riepilogo con quota individuale 6,00 €.
        final riepilogo = await control.richiediRiepilogo(
          dataOra: adesso.add(const Duration(hours: 3)),
          campoId: campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        );
        expect(riepilogo.quotaIndividuale, 6.00);
      });

      test('tc_3_1_8_trentaPartecipanti_riepilogoMostrato', () async {
        // Variante di TC_3.1_8, confine superiore della scelta NP1 "numero
        // valido coerente con la tipologia": 30 partecipanti per il 5vs5
        // (massimo della decisione F), 15/12/2026 20:00, slot libero, Campo
        // Milone Sarno (60,00 €), Pubblica.
        // Esito atteso (UC_PAR_1 passo 3, D25): riepilogo con quota
        // individuale 60,00 / 30 = 2,00 €.
        final riepilogo = await control.richiediRiepilogo(
          dataOra: DateTime(2026, 12, 15, 20),
          campoId: campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 30,
          privacy: PrivacyPartita.pubblica,
        );
        expect(riepilogo.quotaIndividuale, 2.00);
      });
    });
  });
}
