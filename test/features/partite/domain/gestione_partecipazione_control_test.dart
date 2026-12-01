// Test di GestionePartecipazioneControl (KCK-248): conferma e ritiro della
// presenza (RSVP) e contatore dei posti disponibili.
//
// Un test per ogni test frame di F2 in docs/test/cp_UC_PAR_1_UC_PAG_1.md §3.2
// (TF_PAR_04..TF_PAR_09), piu' il caso "partita annullata" citato nel ticket.
// Gli esiti attesi vengono dal category partition (RF_PAR_2, SC_PAR_2,
// statechart della partita, DG3, RNF_A_2, DECISIONI_RAD D8), non dal codice.
//
// Si usano i repository in memoria: InMemoryPartecipazioneRepository simula la
// Edge Function `rsvp` che serializza le richieste come `gestisci_rsvp`.
// Dati di test fittizi.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/partite/data/in_memory_partecipazione_repository.dart';
import 'package:kickly/features/partite/data/in_memory_partita_repository.dart';
import 'package:kickly/features/partite/domain/gestione_partecipazione_control.dart';
import 'package:kickly/features/partite/domain/partecipazione.dart';
import 'package:kickly/features/partite/domain/partita.dart';

void main() {
  // Giocatore che invia l'RSVP nei test (id fittizio).
  const giocatoreId = '3c9e5f10-0000-4000-8000-0000000000a1';
  // Secondo giocatore per gli RSVP simultanei (TF_PAR_07).
  const altroGiocatoreId = '3c9e5f10-0000-4000-8000-0000000000b2';
  // Organizzatore fittizio della partita.
  const organizzatoreId = '3c9e5f10-0000-4000-8000-000000000001';
  // Partita 5vs5: servono 10 partecipanti.
  const numPartecipantiRichiesti = 10;

  late InMemoryPartitaRepository partitaRepository;
  late InMemoryPartecipazioneRepository partecipazioneRepository;
  late GestionePartecipazioneControl control;

  setUp(() {
    partitaRepository = InMemoryPartitaRepository();
    partecipazioneRepository = InMemoryPartecipazioneRepository(
      partitaRepository: partitaRepository,
    );
    control = GestionePartecipazioneControl(
      partecipazioneRepository: partecipazioneRepository,
      partitaRepository: partitaRepository,
    );
  });

  /// Crea una partita 5vs5 pubblica con lo stato indicato.
  Future<Partita> creaPartita(String stato) {
    return partitaRepository.createPartita(
      Partita(
        id: '',
        giocatoreId: organizzatoreId,
        dataOra: DateTime.utc(2026, 12, 20, 20),
        tipologia: TipologiaPartita.cinqueVsCinque,
        privacy: PrivacyPartita.pubblica,
        numPartecipantiRichiesti: numPartecipantiRichiesti,
        stato: stato,
      ),
    );
  }

  /// Partecipazione confermata fittizia del giocatore indicato.
  Partecipazione confermata(String partitaId, String giocatore, int n) {
    return Partecipazione(
      id: 'pre-$n',
      giocatoreId: giocatore,
      partitaId: partitaId,
      rispostaStato: RispostaStato.confermata,
      dataRisposta: DateTime.utc(2026, 11, 25, 10),
      golPartita: 0,
      assistPartita: 0,
    );
  }

  /// Prepara [quanti] partecipazioni confermate di altri giocatori fittizi,
  /// piu' quella di [giocatoreId] se [includiGiocatore] e' vero.
  void preparaConfermati(
    String partitaId,
    int quanti, {
    bool includiGiocatore = false,
  }) {
    final lista = <Partecipazione>[
      for (var i = 0; i < quanti; i++)
        confermata(
          partitaId,
          '3c9e5f10-0000-4000-8000-${(100 + i).toString().padLeft(12, '0')}',
          i,
        ),
      if (includiGiocatore) confermata(partitaId, giocatoreId, 999),
    ];
    partecipazioneRepository.simulaAggiornamentoRealtime(partitaId, lista);
  }

  /// Numero di partecipazioni confermate registrate per la partita.
  Future<int> contaConfermate(String partitaId) async {
    final tutte = await partecipazioneRepository.findByPartita(partitaId);
    return tutte
        .where((p) => p.rispostaStato == RispostaStato.confermata)
        .length;
  }

  /// Posti disponibili letti dal contatore in tempo reale del Control.
  Future<int> postiDisponibili(String partitaId) {
    return control.osservaPostiDisponibili(partitaId).first;
  }

  group('F2 conferma o ritiro presenza (RF_PAR_2, SC_PAR_2, DG3)', () {
    test('tf_par_04_piuPostiLiberi_confermaRegistrata', () async {
      // Verifica il caso base dell'RSVP: con piu' posti liberi la conferma
      // e' accettata e il contatore scende di uno.
      // Preparazione: partita "Aperta" da 10 con 8 confermati (2 posti
      // liberi); il Giocatore non ha risposto.
      // Esito atteso (RF_PAR_2, SC_PAR_2): risposta registrata, contatore da
      // 2 a 1, Giocatore tra i presenti confermati; la partita resta
      // "Aperta" perche' il numero richiesto non e' raggiunto (statechart).
      final partita = await creaPartita(StatoPartita.aperta);
      preparaConfermati(partita.id, 8);
      expect(await postiDisponibili(partita.id), 2);

      partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
      await control.confermaPresenza(partita.id);

      expect(await postiDisponibili(partita.id), 1);
      final mia = await partecipazioneRepository.findByGiocatoreEPartita(
        giocatoreId,
        partita.id,
      );
      expect(mia, isNotNull);
      expect(mia!.rispostaStato, RispostaStato.confermata);
      expect(await contaConfermate(partita.id), 9);
      expect(
        (await partitaRepository.findById(partita.id))!.stato,
        StatoPartita.aperta,
      );
    });

    test('tf_par_05_ultimoPosto_partitaCompleta', () async {
      // Verifica il valore limite dell'ultimo posto e la transizione
      // Aperta -> Completa dello statechart.
      // Preparazione: partita "Aperta" da 10 con 9 confermati (1 posto
      // libero).
      // Esito atteso (RF_PAR_2, statechart): risposta registrata, contatore
      // a 0, partita "Completa".
      final partita = await creaPartita(StatoPartita.aperta);
      preparaConfermati(partita.id, 9);
      expect(await postiDisponibili(partita.id), 1);

      partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
      await control.confermaPresenza(partita.id);

      expect(await postiDisponibili(partita.id), 0);
      final mia = await partecipazioneRepository.findByGiocatoreEPartita(
        giocatoreId,
        partita.id,
      );
      expect(mia?.rispostaStato, RispostaStato.confermata);
      expect(await contaConfermate(partita.id), numPartecipantiRichiesti);
      expect(
        (await partitaRepository.findById(partita.id))!.stato,
        StatoPartita.completa,
      );
    });

    test('tf_par_06_nessunPostoLibero_partitaAlCompleto', () async {
      // Verifica che non ci sia overbooking: a partita piena la conferma e'
      // rifiutata con il messaggio deciso dai PM.
      // Preparazione: partita "Completa" con 10 confermati su 10; il
      // Giocatore non ha risposto.
      // Esito atteso (SC_PAR_2, DG3, RNF_A_2, D8): risposta non registrata,
      // contatore invariato a 0, messaggio "Partita al completo"; la partita
      // resta "Completa".
      final partita = await creaPartita(StatoPartita.completa);
      preparaConfermati(partita.id, numPartecipantiRichiesti);
      expect(await postiDisponibili(partita.id), 0);

      partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
      await expectLater(
        control.confermaPresenza(partita.id),
        throwsA(
          isA<PartitaAlCompletoException>().having(
            (e) => e.message,
            'message',
            'Partita al completo',
          ),
        ),
      );

      expect(await postiDisponibili(partita.id), 0);
      expect(
        await partecipazioneRepository.findByGiocatoreEPartita(
          giocatoreId,
          partita.id,
        ),
        isNull,
      );
      expect(await contaConfermate(partita.id), numPartecipantiRichiesti);
      expect(
        (await partitaRepository.findById(partita.id))!.stato,
        StatoPartita.completa,
      );
    });

    test('tf_par_07_dueRsvpSimultaneiUltimoPosto_unaSolaConferma', () async {
      // Verifica l'affidabilita' dell'RSVP sotto concorrenza (DG3): due
      // conferme nello stesso istante sull'ultimo posto non devono produrre
      // overbooking.
      // Preparazione: partita "Aperta" da 10 con 9 confermati (1 posto
      // libero); due Giocatori diversi confermano senza attendere l'uno
      // l'altro (il repository legge il giocatore al momento della chiamata,
      // come il token della richiesta HTTP).
      // Esito atteso (DG3, RNF_A_2): una sola delle due conferme registrata,
      // contatore a 0 (mai sotto), confermati = 10 (non oltre il richiesto).
      // L'altra conferma e' rifiutata come a partita piena (D8: "Partita al
      // completo").
      final partita = await creaPartita(StatoPartita.aperta);
      preparaConfermati(partita.id, 9);

      partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
      final primo = control.confermaPresenza(partita.id);
      partecipazioneRepository.giocatoreAutenticatoId = altroGiocatoreId;
      final secondo = control.confermaPresenza(partita.id);

      // Raccoglie l'esito di ciascuna richiesta senza interrompersi alla
      // prima eccezione.
      Future<Object?> esito(Future<void> f) =>
          f.then<Object?>((_) => null, onError: (Object e) => e);
      final esiti = await Future.wait([esito(primo), esito(secondo)]);

      final riuscite = esiti.where((e) => e == null).length;
      final rifiutate = esiti.whereType<PartitaAlCompletoException>().length;
      expect(riuscite, 1, reason: 'esiti: $esiti');
      expect(rifiutate, 1, reason: 'esiti: $esiti');

      expect(await postiDisponibili(partita.id), 0);
      expect(await contaConfermate(partita.id), numPartecipantiRichiesti);
      final miaA = await partecipazioneRepository.findByGiocatoreEPartita(
        giocatoreId,
        partita.id,
      );
      final miaB = await partecipazioneRepository.findByGiocatoreEPartita(
        altroGiocatoreId,
        partita.id,
      );
      // Esattamente uno dei due giocatori risulta confermato.
      expect(
        [
          miaA,
          miaB,
        ].where((p) => p?.rispostaStato == RispostaStato.confermata).length,
        1,
      );
      expect(
        (await partitaRepository.findById(partita.id))!.stato,
        StatoPartita.completa,
      );
    });

    test(
      'tf_par_08_presenzaGiaConfermata_nessunaSecondaPartecipazione',
      () async {
        // Verifica l'associazione univoca Giocatore-Partita: una seconda
        // conferma non crea un'altra Partecipazione ne' consuma un posto.
        // Preparazione: partita "Aperta" da 10 con 5 confermati, tra cui il
        // Giocatore (5 posti liberi).
        // Esito atteso (tabella degli oggetti, RF_PAR_2): nessuna seconda
        // Partecipazione, contatore invariato a 5. Il cp non stabilisce un
        // messaggio per questo caso, quindi il test non impone ne' esclude
        // un errore applicativo: verifica solo lo stato.
        final partita = await creaPartita(StatoPartita.aperta);
        preparaConfermati(partita.id, 4, includiGiocatore: true);
        expect(await postiDisponibili(partita.id), 5);

        partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
        try {
          await control.confermaPresenza(partita.id);
        } on AppException {
          // Ammesso: l'esito atteso riguarda solo i dati registrati.
        }

        expect(await postiDisponibili(partita.id), 5);
        final tutte = await partecipazioneRepository.findByPartita(partita.id);
        expect(tutte.where((p) => p.giocatoreId == giocatoreId).length, 1);
        expect(await contaConfermate(partita.id), 5);
        expect(
          (await partitaRepository.findById(partita.id))!.stato,
          StatoPartita.aperta,
        );
      },
    );

    test('tf_par_09_ritiroDaPartitaCompleta_tornaAperta', () async {
      // Verifica il ritiro di un confermato e la transizione Completa ->
      // Aperta dello statechart.
      // Preparazione: partita "Completa" con 10 confermati su 10, tra cui il
      // Giocatore.
      // Esito atteso (RF_PAR_2, statechart): posto liberato, contatore da 0
      // a 1, partita di nuovo "Aperta"; il Giocatore non e' piu' tra i
      // confermati.
      final partita = await creaPartita(StatoPartita.completa);
      preparaConfermati(
        partita.id,
        numPartecipantiRichiesti - 1,
        includiGiocatore: true,
      );
      expect(await postiDisponibili(partita.id), 0);

      partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
      await control.ritiraPresenza(partita.id);

      expect(await postiDisponibili(partita.id), 1);
      final mia = await partecipazioneRepository.findByGiocatoreEPartita(
        giocatoreId,
        partita.id,
      );
      expect(mia?.rispostaStato, isNot(RispostaStato.confermata));
      expect(await contaConfermate(partita.id), numPartecipantiRichiesti - 1);
      expect(
        (await partitaRepository.findById(partita.id))!.stato,
        StatoPartita.aperta,
      );
    });

    test('rsvp_partita_annullata_rifiutato', () async {
      // Caso citato nel ticket KCK-248 (nessun test frame): lo statechart non
      // prevede RSVP in una partita "Annullata" (stato finale).
      // Preparazione: partita "Annullata" con 3 confermati; il Giocatore non
      // ha risposto.
      // Esito atteso (ticket): conferma rifiutata con
      // PartitaNonApertaException, nessuna partecipazione registrata, la
      // partita resta "Annullata".
      final partita = await creaPartita(StatoPartita.annullata);
      preparaConfermati(partita.id, 3);

      partecipazioneRepository.giocatoreAutenticatoId = giocatoreId;
      await expectLater(
        control.confermaPresenza(partita.id),
        throwsA(isA<PartitaNonApertaException>()),
      );

      expect(
        await partecipazioneRepository.findByGiocatoreEPartita(
          giocatoreId,
          partita.id,
        ),
        isNull,
      );
      expect(
        (await partecipazioneRepository.findByPartita(partita.id)).length,
        3,
      );
      expect(
        (await partitaRepository.findById(partita.id))!.stato,
        StatoPartita.annullata,
      );
    });
  });
}
