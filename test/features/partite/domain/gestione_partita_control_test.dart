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
// Fase 1: TC_3.1_1..5 con le loro varianti e le varianti di calcolaQuota di
// TC_3.1_8. I Repository sono mock mocktail (nessun accesso a DB o Supabase);
// i Control sono reali. Le date sono LOCALI, come le inserisce l'utente, e
// l'orologio e' fisso: i test passano con qualsiasi fuso orario.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/domain/gestione_partita_control.dart';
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
}
