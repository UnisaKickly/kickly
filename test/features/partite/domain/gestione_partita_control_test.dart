// Test di unita' di GestionePartitaControl per UC_PAR_1 Creazione Partita (RF_PAR_1, KCK-313)
// e per l'annullamento della partita (RF_PAR_3, KCK-321).
//
// Un test per ogni test case TC_3.1_1..9 (docs/test/C12_TP.md sez. 11.3.1 e
// docs/test/C12_TCS.md sez. 1.3.1). Gli esiti attesi vengono dal caso d'uso
// docs/rad/uc/UC_PAR_1_CreazionePartita.md, dagli oracoli della TCS e dalle
// decisioni dei PM riportate nel ticket (slot di 1 ora, quota arrotondata per
// eccesso al centesimo, anticipo minimo 3 ore, partecipanti pari tra 2n e 30,
// orari "lun-dom HH:MM-HH:MM" in ora locale, fino a 3 alternative con passo
// 30 minuti, '23P01' per slot preso, AppException.network -> E1, una sola
// chiamata creaPartitaConSlot con stato Aperta), mai dal codice.
// Per l'annullamento un test per ogni test case TC_3.3_1..5 (C12_TP.md sez.
// 11.3.3, C12_TCS.md sez. 1.3.3): vedi il commento prima del gruppo TC_3.3.
// TC_5.3_1 (rimborso, CAP1, KCK-323) sta qui perche' la richiesta oltre il
// tempo limite la rifiuta l'annullamento, prima di qualsiasi rimborso.
//
// I Control sono reali (GestionePartitaControl, PrenotazioneControl,
// GestioneCampiControl); sono mock mocktail i Repository e
// GestioneTransazioniControl (il rimborso e' di KCK-323). Le date sono
// LOCALI e l'orologio e' fisso: i valori UTC si ricavano con toUtc().

import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/partite/domain/gestione_partita_control.dart';
import 'package:kickly/features/pagamenti/domain/gateway_pagamenti.dart';
import 'package:kickly/features/pagamenti/domain/gestione_transazioni_control.dart';
import 'package:kickly/features/partite/domain/partita.dart';
import 'package:kickly/features/partite/domain/partita_repository.dart';
import 'package:kickly/features/partite/domain/prenotazione.dart';
import 'package:kickly/features/partite/domain/prenotazione_control.dart';
import 'package:kickly/features/partite/domain/prenotazione_repository.dart';
import 'package:kickly/features/strutture/domain/campo_repository.dart';
import 'package:kickly/features/strutture/domain/gestione_campi_control.dart';
import 'package:mocktail/mocktail.dart';

class _MockPrenotazioneRepository extends Mock
    implements PrenotazioneRepository {}

class _MockCampoRepository extends Mock implements CampoRepository {}

class _MockPartitaRepository extends Mock implements PartitaRepository {}

class _MockGestioneTransazioniControl extends Mock
    implements GestioneTransazioniControl {}

/// Campo Milone Sarno dei test case: aperto tutti i giorni, tariffa 60,00 €.
const _campoMiloneSarno = 'campo-milone-sarno';
const _orariMiloneSarno = 'lun-dom 08:00-23:00';
const _tariffaMiloneSarno = 60.0;

/// Organizzatore (utente autenticato) e lega "Amici del Calcetto" (TC_3.1_9).
const _organizzatore = 'giocatore-organizzatore';
const _legaAmiciDelCalcetto = 'lega-amici-del-calcetto';

/// Ora corrente fissa, in ora locale: 02/12/2026 10:00.
final _adesso = DateTime(2026, 12, 2, 10, 0);

/// Formatta un istante come 'AAAA-MM-GGTHH:MM' in UTC, partendo da una data
/// locale: nessun valore UTC e' scritto a mano.
String _utc(DateTime locale) {
  final u = locale.toUtc();
  String due(int n) => n.toString().padLeft(2, '0');
  return '${u.year}-${due(u.month)}-${due(u.day)}T${due(u.hour)}:${due(u.minute)}';
}

/// Intervallo di uno slot di 1 ora (decisione PM) che inizia a [inizio]
/// locale, nel formato del repository.
String _intervalloSlot(DateTime inizio) =>
    '${_utc(inizio)}/${_utc(inizio.add(const Duration(hours: 1)))}';

void main() {
  late _MockPrenotazioneRepository prenotazioneRepository;
  late _MockCampoRepository campoRepository;
  late _MockPartitaRepository partitaRepository;
  late _MockGestioneTransazioniControl gestioneTransazioniControl;
  late GestionePartitaControl control;

  setUpAll(() {
    registerFallbackValue(
      Partita(
        id: '',
        giocatoreId: '',
        dataOra: DateTime(2026),
        tipologia: TipologiaPartita.cinqueVsCinque,
        privacy: PrivacyPartita.pubblica,
        numPartecipantiRichiesti: 10,
        stato: StatoPartita.aperta,
      ),
    );
    registerFallbackValue(
      const Prenotazione(
        id: '',
        partitaId: '',
        campoId: '',
        intervallo: '',
        statoBlocco: StatoBlocco.bloccato,
        costoConcordato: 0,
        quotaIndividuale: 0,
        commissione: 0,
        nettoGestore: 0,
      ),
    );
    registerFallbackValue(DateTime(2026));
  });

  setUp(() {
    prenotazioneRepository = _MockPrenotazioneRepository();
    campoRepository = _MockCampoRepository();
    partitaRepository = _MockPartitaRepository();
    gestioneTransazioniControl = _MockGestioneTransazioniControl();
    final gestioneCampiControl = GestioneCampiControl(
      campoRepository: campoRepository,
    );
    control = GestionePartitaControl(
      prenotazioneControl: PrenotazioneControl(
        prenotazioneRepository: prenotazioneRepository,
        gestioneCampiControl: gestioneCampiControl,
        orologio: () => _adesso,
      ),
      gestioneCampiControl: gestioneCampiControl,
      partitaRepository: partitaRepository,
      gestioneTransazioniControl: gestioneTransazioniControl,
      orologio: () => _adesso,
    );

    // Campo Milone Sarno esistente, con orari e tariffa.
    when(() => campoRepository.getDisponibilita(_campoMiloneSarno))
        .thenAnswer((_) async => _orariMiloneSarno);
    when(() => campoRepository.getTariffa(_campoMiloneSarno))
        .thenAnswer((_) async => _tariffaMiloneSarno);
    // Di default nessuno slot occupato: ogni slot e' libero.
    when(() => prenotazioneRepository.findSlotOccupati(any(), any(), any()))
        .thenAnswer((_) async => <String>[]);
  });

  /// Configura creaPartitaConSlot perche' restituisca le righe "salvate",
  /// copiando i dati ricevuti e assegnando gli id come farebbe il database.
  void salvataggioRiuscito() {
    when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
        .thenAnswer((invocation) async {
          final p = invocation.positionalArguments[0] as Partita;
          final pr = invocation.positionalArguments[1] as Prenotazione;
          return (
            partita: Partita(
              id: 'partita-1',
              giocatoreId: p.giocatoreId,
              legaId: p.legaId,
              dataOra: p.dataOra,
              tipologia: p.tipologia,
              privacy: p.privacy,
              numPartecipantiRichiesti: p.numPartecipantiRichiesti,
              stato: p.stato,
            ),
            prenotazione: Prenotazione(
              id: 'prenotazione-1',
              partitaId: 'partita-1',
              campoId: pr.campoId,
              intervallo: pr.intervallo,
              statoBlocco: pr.statoBlocco,
              scadenzaBlocco: pr.scadenzaBlocco,
              costoConcordato: 60,
              quotaIndividuale: 6,
              commissione: pr.commissione,
              nettoGestore: pr.nettoGestore,
            ),
          );
        });
  }

  /// Crea una partita pubblica per verificare l'elenco della Dashboard.
  Partita partitaPubblica({
    required String id,
    required String stato,
    required DateTime dataOra,
  }) {
    return Partita(
      id: id,
      giocatoreId: _organizzatore,
      dataOra: dataOra,
      tipologia: TipologiaPartita.cinqueVsCinque,
      privacy: PrivacyPartita.pubblica,
      numPartecipantiRichiesti: 10,
      stato: stato,
    );
  }

  group('visualizzaPartitePubbliche', () {
    test('filtra gli stati e ordina per data crescente', () async {
      final List<Partita> pubbliche = [
        partitaPubblica(
          id: 'conclusa-passata',
          stato: StatoPartita.conclusa,
          dataOra: _adesso.subtract(const Duration(days: 2)),
        ),
        partitaPubblica(
          id: 'completa-futura-1',
          stato: StatoPartita.completa,
          dataOra: _adesso.add(const Duration(hours: 1)),
        ),
        partitaPubblica(
          id: 'aperta-futura',
          stato: StatoPartita.aperta,
          dataOra: _adesso.add(const Duration(hours: 2)),
        ),
        partitaPubblica(
          id: 'completa-futura-2',
          stato: StatoPartita.completa,
          dataOra: _adesso.add(const Duration(hours: 3)),
        ),
        partitaPubblica(
          id: 'aperta-passata',
          stato: StatoPartita.aperta,
          dataOra: _adesso.subtract(const Duration(hours: 2)),
        ),
        partitaPubblica(
          id: 'completa-passata',
          stato: StatoPartita.completa,
          dataOra: _adesso.subtract(const Duration(hours: 1)),
        ),
        partitaPubblica(
          id: 'confermata-futura',
          stato: StatoPartita.confermata,
          dataOra: _adesso.add(const Duration(hours: 4)),
        ),
        partitaPubblica(
          id: 'annullata-futura',
          stato: StatoPartita.annullata,
          dataOra: _adesso.add(const Duration(hours: 5)),
        ),
        partitaPubblica(
          id: 'conclusa-futura',
          stato: StatoPartita.conclusa,
          dataOra: _adesso.add(const Duration(hours: 6)),
        ),
      ];
      when(() => partitaRepository.findPubbliche())
          .thenAnswer((_) async => pubbliche);

      final List<Partita> risultato = await control
          .visualizzaPartitePubbliche();

      expect(risultato.map((Partita p) => p.id).toList(), [
        'conclusa-passata',
        'completa-futura-1',
        'aperta-futura',
        'completa-futura-2',
        'conclusa-futura',
      ]);
    });
  });

  group('UC_PAR_1 Creazione Partita (TC_3.1)', () {
    // TC_3.1_1 (DT2). Verifica che una data passata blocchi la creazione.
    // Preparazione: orologio al 02/12/2026 10:00; Campo Milone Sarno con slot
    // libero; input 10/11/2026 19:00, 5vs5, 10 partecipanti, Pubblica.
    // Esito atteso (TCS TC_3.1_1): errore sulla data/ora, nessuna partita
    // creata e nessuno slot prenotato.
    test('tc_3_1_1_dataPassata_bloccaCreazioneSenzaPrenotare', () async {
      await expectLater(
        control.richiediRiepilogo(
          dataOra: DateTime(2026, 11, 10, 19, 0),
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        ),
        throwsA(
          isA<ParametriPartitaNonValidiException>().having(
            (e) => e.campo,
            'campo',
            ParametriPartitaNonValidiException.campoDataOra,
          ),
        ),
      );
      // Stato dopo: nessuna partita salvata, nessuno slot prenotato.
      verifyNever(
        () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
      );
      verifyNever(() => prenotazioneRepository.createPrenotazione(any()));
    });

    // TC_3.1_2 (DT3). Verifica che data/ora mancante impedisca il
    // salvataggio. Preparazione: data/ora vuota (null), Campo Milone Sarno,
    // 5vs5, 10 partecipanti, Pubblica.
    // Esito atteso (TCS TC_3.1_2): errore sull'obbligatorieta' di data e ora,
    // nessun salvataggio.
    test('tc_3_1_2_dataOraVuota_segnalaObbligatorieta', () async {
      await expectLater(
        control.richiediRiepilogo(
          dataOra: null,
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        ),
        throwsA(
          isA<ParametriPartitaNonValidiException>().having(
            (e) => e.campo,
            'campo',
            ParametriPartitaNonValidiException.campoDataOra,
          ),
        ),
      );
      verifyNever(
        () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
      );
    });

    // TC_3.1_3 (DT1, SC2). Verifica che senza struttura sportiva la partita
    // non si crei. Preparazione: 15/12/2026 20:00, campo non selezionato
    // (null), 5vs5, 10, Pubblica.
    // Esito atteso (TCS TC_3.1_3): errore che chiede di selezionare un campo
    // valido, nessuna partita creata.
    test('tc_3_1_3_campoNonSelezionato_richiedeCampoValido', () async {
      await expectLater(
        control.richiediRiepilogo(
          dataOra: DateTime(2026, 12, 15, 20, 0),
          campoId: null,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        ),
        throwsA(
          isA<ParametriPartitaNonValidiException>().having(
            (e) => e.campo,
            'campo',
            ParametriPartitaNonValidiException.campoCampo,
          ),
        ),
      );
      verifyNever(
        () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
      );
    });

    // TC_3.1_4 (DT1, SC1, TP1, NP2). Verifica che 0 partecipanti blocchi la
    // procedura. Preparazione: 15/12/2026 20:00, Campo Milone Sarno libero,
    // 5vs5, 0 partecipanti, Pubblica.
    // Esito atteso (TCS TC_3.1_4 e decisione PM: pari, >= 2n, <= 30): errore
    // sul numero di partecipanti, procedura bloccata.
    test('tc_3_1_4_zeroPartecipanti_bloccaProcedura', () async {
      await expectLater(
        control.richiediRiepilogo(
          dataOra: DateTime(2026, 12, 15, 20, 0),
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 0,
          privacy: PrivacyPartita.pubblica,
        ),
        throwsA(
          isA<ParametriPartitaNonValidiException>().having(
            (e) => e.campo,
            'campo',
            ParametriPartitaNonValidiException.campoNumPartecipantiRichiesti,
          ),
        ),
      );
      verifyNever(
        () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
      );
    });

    // TC_3.1_5 (DT1, SC1, TP2). Verifica che senza tipologia la partita non
    // si registri. Preparazione: 15/12/2026 20:00, Campo Milone Sarno libero,
    // tipologia non selezionata (null), 10, Pubblica.
    // Esito atteso (TCS TC_3.1_5): errore che invita a selezionare il formato
    // di gioco, nessuna partita registrata.
    test('tc_3_1_5_tipologiaNonSelezionata_invitaASelezionarla', () async {
      await expectLater(
        control.richiediRiepilogo(
          dataOra: DateTime(2026, 12, 15, 20, 0),
          campoId: _campoMiloneSarno,
          tipologia: null,
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        ),
        throwsA(
          isA<ParametriPartitaNonValidiException>().having(
            (e) => e.campo,
            'campo',
            ParametriPartitaNonValidiException.campoTipologia,
          ),
        ),
      );
      verifyNever(
        () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
      );
    });

    // TC_3.1_6 (DT1, SC1, TP1, NP1, PR1, DC2). Verifica il flusso A1: slot
    // occupato. Preparazione: lo slot 15/12/2026 20:00-21:00 del Campo Milone
    // Sarno (aperto 08:00-23:00) e' gia' prenotato; input 5vs5, 10, Pubblica.
    // Esito atteso (UC_PAR_1 A1, TCS TC_3.1_6, decisione PM): la partita non
    // si crea; SlotNonDisponibileException con al massimo 3 alternative della
    // stessa giornata, passo 30 minuti, le piu' vicine e a parita' la piu'
    // presto: 19:00 e 21:00 (a 60 minuti), poi 18:30 (a 90, prima di 21:30).
    test('tc_3_1_6_slotOccupato_suggerisceAlternativeSenzaCreare', () async {
      final richiesto = DateTime(2026, 12, 15, 20, 0);
      when(() => prenotazioneRepository.findSlotOccupati(any(), any(), any()))
          .thenAnswer((_) async => [_intervalloSlot(richiesto)]);

      Object? errore;
      try {
        await control.richiediRiepilogo(
          dataOra: richiesto,
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
        );
      } catch (e) {
        errore = e;
      }

      expect(errore, isA<SlotNonDisponibileException>());
      final alternative =
          (errore! as SlotNonDisponibileException).slotAlternativi;
      expect(alternative.length, lessThanOrEqualTo(3));
      // Alternative in ora locale, stessa giornata, le piu' vicine.
      expect(alternative.every((d) => !d.isUtc), isTrue);
      expect(alternative.toSet(), {
        DateTime(2026, 12, 15, 19, 0),
        DateTime(2026, 12, 15, 21, 0),
        DateTime(2026, 12, 15, 18, 30),
      });
      // Stato dopo: nessuna partita creata e nessuno slot prenotato.
      verifyNever(
        () => prenotazioneRepository.creaPartitaConSlot(any(), any()),
      );
      verifyNever(() => prenotazioneRepository.createPrenotazione(any()));
    });

    // TC_3.1_7 (DT1, SC1, TP1, NP1, PR1, DC1, CN2). Verifica il flusso E1:
    // rete assente alla conferma. Preparazione: slot 15/12/2026 20:00 libero,
    // riepilogo gia' mostrato; creaPartitaConSlot fallisce con
    // AppException.network.
    // Esito atteso (UC_PAR_1 E1, TCS TC_3.1_7, decisione PM):
    // CreazionePartitaNonRiuscitaException che invita a riprovare; l'evento
    // non e' registrato e lo slot non e' bloccato (nessun'altra scrittura).
    test('tc_3_1_7_reteAssenteAllaConferma_notificaErroreRiprova', () async {
      final dataOra = DateTime(2026, 12, 15, 20, 0);
      await control.richiediRiepilogo(
        dataOra: dataOra,
        campoId: _campoMiloneSarno,
        tipologia: '5vs5',
        numPartecipantiRichiesti: 10,
        privacy: PrivacyPartita.pubblica,
      );
      when(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
          .thenThrow(AppException.network());

      await expectLater(
        control.finalizzaCreazione(
          dataOra: dataOra,
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.pubblica,
          giocatoreId: _organizzatore,
        ),
        throwsA(isA<CreazionePartitaNonRiuscitaException>()),
      );
      // Stato dopo: un solo tentativo atomico, nessuna scrittura separata
      // dello slot (che resterebbe bloccato senza partita).
      verify(() => prenotazioneRepository.creaPartitaConSlot(any(), any()))
          .called(1);
      verifyNever(() => prenotazioneRepository.createPrenotazione(any()));
      verifyNever(
        () => prenotazioneRepository.updateStatoBlocco(any(), any(), any()),
      );
    });

    // TC_3.1_8 (DT1, SC1, TP1, NP1, PR1, DC1, CN1). Verifica il flusso
    // principale con partita pubblica. Preparazione: slot 15/12/2026 20:00
    // libero sul Campo Milone Sarno (tariffa 60,00 €), 5vs5, 10, Pubblica.
    // Esito atteso (UC_PAR_1 passi 1-5, TCS TC_3.1_8, decisioni PM): riepilogo
    // con quota 60,00 x 1 h / 10 = 6,00 €; alla conferma una sola chiamata
    // creaPartitaConSlot con partita in stato "Aperta", organizzatore
    // l'utente, slot di 1 ora 20:00-21:00 sul Campo Milone Sarno.
    test('tc_3_1_8_parametriValidiPubblica_creaPartitaAperta', () async {
      salvataggioRiuscito();
      final dataOra = DateTime(2026, 12, 15, 20, 0);

      final riepilogo = await control.richiediRiepilogo(
        dataOra: dataOra,
        campoId: _campoMiloneSarno,
        tipologia: '5vs5',
        numPartecipantiRichiesti: 10,
        privacy: PrivacyPartita.pubblica,
      );
      expect(riepilogo.tariffaOraria, 60.0);
      expect(riepilogo.quotaIndividuale, 6.0);
      expect(control.calcolaQuota(60.0, 10), 6.0);

      final risultato = await control.finalizzaCreazione(
        dataOra: dataOra,
        campoId: _campoMiloneSarno,
        tipologia: '5vs5',
        numPartecipantiRichiesti: 10,
        privacy: PrivacyPartita.pubblica,
        giocatoreId: _organizzatore,
      );

      final catturati = verify(
        () => prenotazioneRepository.creaPartitaConSlot(
          captureAny(),
          captureAny(),
        ),
      ).captured;
      expect(catturati.length, 2, reason: 'una sola chiamata atomica');
      final partita = catturati[0] as Partita;
      final prenotazione = catturati[1] as Prenotazione;
      expect(partita.stato, StatoPartita.aperta);
      expect(partita.giocatoreId, _organizzatore);
      expect(partita.dataOra.isAtSameMomentAs(dataOra), isTrue);
      expect(partita.tipologia, TipologiaPartita.cinqueVsCinque);
      expect(partita.privacy, PrivacyPartita.pubblica);
      expect(partita.legaId, isNull);
      expect(partita.numPartecipantiRichiesti, 10);
      expect(prenotazione.campoId, _campoMiloneSarno);
      expect(prenotazione.intervallo, _intervalloSlot(dataOra));
      verifyNever(() => prenotazioneRepository.createPrenotazione(any()));

      // Stato restituito alla GUI per il messaggio di successo.
      expect(risultato.partita.stato, StatoPartita.aperta);
      expect(risultato.partita.giocatoreId, _organizzatore);
      expect(risultato.prenotazione.campoId, _campoMiloneSarno);
    });

    // TC_3.1_9 (DT1, SC1, TP1, NP1, PR2, DC1, CN1). Verifica il flusso
    // principale con partita privata di lega. Preparazione: utente membro di
    // "Amici del Calcetto", slot 16/12/2026 20:00 libero sul Campo Milone
    // Sarno (60,00 €), 5vs5, 10, Privata.
    // Esito atteso (TCS TC_3.1_9): quota 6,00 €; partita privata della lega,
    // stato "Aperta", organizzatore l'utente, slot prenotato; privacy privata
    // (quindi non visibile nella bacheca pubblica).
    test(
      'tc_3_1_9_parametriValidiPrivataDiLega_creaPartitaPrivataAperta',
      () async {
        salvataggioRiuscito();
        final dataOra = DateTime(2026, 12, 16, 20, 0);

        final riepilogo = await control.richiediRiepilogo(
          dataOra: dataOra,
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.privata,
          legaId: _legaAmiciDelCalcetto,
        );
        expect(riepilogo.quotaIndividuale, 6.0);

        final risultato = await control.finalizzaCreazione(
          dataOra: dataOra,
          campoId: _campoMiloneSarno,
          tipologia: '5vs5',
          numPartecipantiRichiesti: 10,
          privacy: PrivacyPartita.privata,
          legaId: _legaAmiciDelCalcetto,
          giocatoreId: _organizzatore,
        );

        final catturati = verify(
          () => prenotazioneRepository.creaPartitaConSlot(
            captureAny(),
            captureAny(),
          ),
        ).captured;
        expect(catturati.length, 2, reason: 'una sola chiamata atomica');
        final partita = catturati[0] as Partita;
        final prenotazione = catturati[1] as Prenotazione;
        expect(partita.stato, StatoPartita.aperta);
        expect(partita.privacy, PrivacyPartita.privata);
        expect(partita.legaId, _legaAmiciDelCalcetto);
        expect(partita.giocatoreId, _organizzatore);
        expect(partita.dataOra.isAtSameMomentAs(dataOra), isTrue);
        expect(prenotazione.campoId, _campoMiloneSarno);
        expect(prenotazione.intervallo, _intervalloSlot(dataOra));

        expect(risultato.partita.privacy, PrivacyPartita.privata);
        expect(risultato.partita.stato, StatoPartita.aperta);
      },
    );
  });

  // ---------------------------------------------------------------------------
  // RF_PAR_3 Annullamento partita (KCK-321): un test per ogni test case
  // TC_3.3_1..5 (docs/test/C12_TP.md sez. 11.3.3 e docs/test/C12_TCS.md sez.
  // 1.3.3). Esiti attesi dagli oracoli della TCS, dallo statechart
  // SCD_PAR_StatoPartita e da DECISIONI_RAD D5 (24 ore) e D6 (Annullata, slot
  // liberato da PrenotazioneControl, rimborso chiesto a
  // GestioneTransazioniControl). Il messaggio di conferma e il comando non
  // mostrato sono della GUI (KCK-322); la notifica agli iscritti la crea il
  // server (decisione su KCK-321): qui non si verificano.
  // ---------------------------------------------------------------------------

  /// Partita del 15/12/2026 20:00 sul Campo Milone Sarno organizzata da
  /// [_organizzatore], con lo [stato] e la [dataOra] indicati.
  Partita partitaDaAnnullare({required String stato, DateTime? dataOra}) =>
      Partita(
        id: 'partita-1',
        giocatoreId: _organizzatore,
        dataOra: dataOra ?? DateTime(2026, 12, 15, 20, 0),
        tipologia: TipologiaPartita.cinqueVsCinque,
        privacy: PrivacyPartita.pubblica,
        numPartecipantiRichiesti: 10,
        stato: stato,
      );

  /// Prenotazione dello slot della partita sul Campo Milone Sarno.
  const prenotazioneBloccata = Prenotazione(
    id: 'prenotazione-1',
    partitaId: 'partita-1',
    campoId: _campoMiloneSarno,
    intervallo: '',
    statoBlocco: StatoBlocco.bloccato,
    costoConcordato: 60,
    quotaIndividuale: 6,
    commissione: 0,
    nettoGestore: 0,
  );

  /// Configura i mock perche' la partita [partita] esista, abbia lo slot
  /// prenotato e le scritture riescano.
  void partitaPresente(Partita partita) {
    when(() => partitaRepository.findById(partita.id))
        .thenAnswer((_) async => partita);
    when(() => partitaRepository.updateStato(any(), any()))
        .thenAnswer((_) async {});
    when(() => prenotazioneRepository.findByPartita(partita.id))
        .thenAnswer((_) async => prenotazioneBloccata);
    when(() => prenotazioneRepository.updateStatoBlocco(any(), any(), any()))
        .thenAnswer((_) async => prenotazioneBloccata);
    when(() => gestioneTransazioniControl.rimborsaQuote(any())).thenAnswer(
      (_) async => const EsitoRimborso(quoteRimborsate: 0, totale: 0.0),
    );
  }

  /// Nessuna scrittura: la partita resta nel suo stato, lo slot resta
  /// prenotato e nessun rimborso parte.
  void nessunaScrittura() {
    verifyNever(() => partitaRepository.updateStato(any(), any()));
    verifyNever(
      () => prenotazioneRepository.updateStatoBlocco(any(), any(), any()),
    );
    verifyNever(() => gestioneTransazioniControl.rimborsaQuote(any()));
  }

  group('RF_PAR_3 Annullamento partita (TC_3.3)', () {
    // TC_3.3_1 (RA1, RU2). Verifica che un Giocatore non organizzatore non
    // possa annullare. Preparazione: partita "Aperta" del 15/12/2026 20:00
    // organizzata da un altro Giocatore; richiede l'annullamento
    // 'giocatore-iscritto'.
    // Esito atteso (TCS TC_3.3_1): utente non autorizzato ad annullare la
    // partita; il comando non e' disponibile e la partita resta "Aperta".
    test(
      'tc_3_3_1_giocatoreNonOrganizzatore_annullamentoNonAutorizzato',
      () async {
        final partita = partitaDaAnnullare(stato: StatoPartita.aperta);
        partitaPresente(partita);

        expect(
          () => control.verificaAnnullamento(partita, 'giocatore-iscritto'),
          throwsA(isA<AnnullamentoNonAutorizzatoException>()),
        );
        await expectLater(
          control.gestisciAnnullamento(partita.id, 'giocatore-iscritto'),
          throwsA(isA<AnnullamentoNonAutorizzatoException>()),
        );
        nessunaScrittura();
      },
    );

    // TC_3.3_2 (RA1, RU1, SA3). Verifica che una partita conclusa non si
    // possa annullare. Preparazione: l'Organizzatore apre una partita
    // "Conclusa" (stato finale dello statechart).
    // Esito atteso (TCS TC_3.3_2): impossibile annullare una partita gia'
    // annullata o conclusa; il comando non e' disponibile e la partita resta
    // "Conclusa".
    test('tc_3_3_2_partitaConclusa_annullamentoImpossibile', () async {
      final partita = partitaDaAnnullare(stato: StatoPartita.conclusa);
      partitaPresente(partita);

      expect(
        () => control.verificaAnnullamento(partita, _organizzatore),
        throwsA(isA<PartitaNonAnnullabileException>()),
      );
      await expectLater(
        control.gestisciAnnullamento(partita.id, _organizzatore),
        throwsA(isA<PartitaNonAnnullabileException>()),
      );
      nessunaScrittura();
    });

    // TC_3.3_3 (RA1, RU1, SA1, TM2). Verifica il tempo limite di D5 (24 ore
    // prima dell'inizio). Preparazione: orologio al 02/12/2026 10:00;
    // partita "Aperta" sul Campo Milone Sarno che inizia tra 1 ora.
    // Esito atteso (TCS TC_3.3_3): tempo limite per l'annullamento scaduto;
    // il comando non e' disponibile, la partita resta nel suo stato e lo
    // slot resta prenotato.
    test('tc_3_3_3_inizioTraUnOra_tempoLimiteScaduto', () async {
      final partita = partitaDaAnnullare(
        stato: StatoPartita.aperta,
        dataOra: _adesso.add(const Duration(hours: 1)),
      );
      partitaPresente(partita);

      expect(
        () => control.verificaAnnullamento(partita, _organizzatore),
        throwsA(isA<TempoLimiteAnnullamentoScadutoException>()),
      );
      await expectLater(
        control.gestisciAnnullamento(partita.id, _organizzatore),
        throwsA(isA<TempoLimiteAnnullamentoScadutoException>()),
      );
      nessunaScrittura();
    });

    // TC_3.3_4 (RA1, RU1, SA2, TM1, QV2). Flusso corretto con quote versate.
    // Preparazione: partita "Completa" del 15/12/2026 20:00 sul Campo Milone
    // Sarno, 10 iscritti di cui 3 hanno versato la quota di 6,00 €;
    // l'Organizzatore conferma l'annullamento.
    // Esito atteso (TCS TC_3.3_4): stato "Annullata", slot del Campo Milone
    // Sarno liberato, rimborso delle quote versate avviato.
    test(
      'tc_3_3_4_completaConQuoteVersate_annullaLiberaSlotEAvviaRimborso',
      () async {
        final partita = partitaDaAnnullare(stato: StatoPartita.completa);
        partitaPresente(partita);

        await control.gestisciAnnullamento(partita.id, _organizzatore);

        verifyInOrder([
          () => partitaRepository.updateStato(
            'partita-1',
            StatoPartita.annullata,
          ),
          () => prenotazioneRepository.updateStatoBlocco(
            'prenotazione-1',
            StatoBlocco.liberato,
            null,
          ),
          () => gestioneTransazioniControl.rimborsaQuote('partita-1'),
        ]);
        // Un solo rimborso, per la partita annullata.
        verifyNoMoreInteractions(gestioneTransazioniControl);
      },
    );

    // TC_3.3_5 (RA1, RU1, SA1, TM1, QV1). Flusso corretto senza quote.
    // Preparazione: partita "Aperta" del 15/12/2026 20:00 sul Campo Milone
    // Sarno, 6 iscritti e nessuna quota versata; l'Organizzatore conferma
    // l'annullamento.
    // Esito atteso (TCS TC_3.3_5): stato "Annullata", slot del Campo Milone
    // Sarno liberato, nessun rimborso avviato.
    test('tc_3_3_5_apertaSenzaQuote_annullaLiberaSlotSenzaRimborsi', () async {
      final partita = partitaDaAnnullare(stato: StatoPartita.aperta);
      partitaPresente(partita);

      await control.gestisciAnnullamento(partita.id, _organizzatore);

      verifyInOrder([
        () =>
            partitaRepository.updateStato('partita-1', StatoPartita.annullata),
        () => prenotazioneRepository.updateStatoBlocco(
          'prenotazione-1',
          StatoBlocco.liberato,
          null,
        ),
      ]);
      verifyNever(() => gestioneTransazioniControl.rimborsaQuote(any()));
    });
  });

  group('RF_PAG_3 Rimborso quote: annullamento oltre il limite (TC_5.3_1)', () {
    // TC_5.3_1 (CAP1). Verifica che oltre il tempo limite non parta nessun
    // rimborso. Preparazione: l'Organizzatore e' nel dettaglio della partita
    // "Calcetto 5 vs 5 - Centro Sportivo Arechi, Campo 2" in stato
    // "Confermata" e richiede l'annullamento oltre il tempo limite (D5: la
    // partita inizia tra 1 ora, orologio al 02/12/2026 10:00).
    // Esito atteso (TCS TC_5.3_1): partita non annullata, tempo limite
    // scaduto; il comando non e' disponibile, la partita resta nel suo
    // stato, lo slot resta prenotato e nessun rimborso viene avviato.
    test('tc_5_3_1_confermataOltreIlLimite_nessunRimborso', () async {
      final partita = partitaDaAnnullare(
        stato: StatoPartita.confermata,
        dataOra: _adesso.add(const Duration(hours: 1)),
      );
      partitaPresente(partita);

      expect(
        () => control.verificaAnnullamento(partita, _organizzatore),
        throwsA(isA<TempoLimiteAnnullamentoScadutoException>()),
      );
      await expectLater(
        control.gestisciAnnullamento(partita.id, _organizzatore),
        throwsA(isA<TempoLimiteAnnullamentoScadutoException>()),
      );
      nessunaScrittura();
    });
  });
}
