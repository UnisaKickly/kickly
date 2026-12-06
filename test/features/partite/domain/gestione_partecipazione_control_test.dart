// Test di unita' di GestionePartecipazioneControl con i repository mockati
// (mocktail), come prevede il Test Plan (C12_TP sez. 6 e 11.3.2). Un test per
// ogni test case di RF_PAR_2 (TC_3.2_1...6 di C12_TCS sez. 1.3.2): dati e
// oracoli vengono dalla TCS, non dal codice.
//
// Chi decide se c'e' posto e il passaggio Aperta <-> Completa e' il server
// (Edge Function `rsvp`, DG3): qui l'esito del server e' simulato dal
// repository e si verifica che il Control lo traduca nell'esito atteso e che
// i posti disponibili mostrati (n. richiesto - confermate) siano quelli della
// TCS.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/domain/gestione_partecipazione_control.dart';
import 'package:kickly/features/partite/domain/partecipazione.dart';
import 'package:kickly/features/partite/domain/partecipazione_repository.dart';
import 'package:kickly/features/partite/domain/partita.dart';
import 'package:kickly/features/partite/domain/partita_repository.dart';
import 'package:mocktail/mocktail.dart';

/// PartecipazioneRepository finto: simula le risposte del server.
class _PartecipazioneRepositoryFinto extends Mock
    implements PartecipazioneRepository {}

/// PartitaRepository finto: fornisce il numero di partecipanti richiesti.
class _PartitaRepositoryFinto extends Mock implements PartitaRepository {}

const String _partitaId = 'partita-rsvp';

/// Partita da 10 partecipanti richiesti (TC_3.2_*: "n/10").
Partita _partita(String stato) => Partita(
  id: _partitaId,
  giocatoreId: 'organizzatore',
  dataOra: DateTime.utc(2026, 12, 20, 19),
  tipologia: TipologiaPartita.cinqueVsCinque,
  privacy: PrivacyPartita.privata,
  numPartecipantiRichiesti: 10,
  stato: stato,
);

/// [n] partecipazioni confermate della partita.
List<Partecipazione> _confermate(int n) => List<Partecipazione>.generate(
  n,
  (int i) => Partecipazione(
    id: 'partecipazione-$i',
    giocatoreId: 'giocatore-$i',
    partitaId: _partitaId,
    rispostaStato: RispostaStato.confermata,
    dataRisposta: DateTime.utc(2026, 12, 1),
    golPartita: 0,
    assistPartita: 0,
  ),
);

void main() {
  late _PartecipazioneRepositoryFinto partecipazioni;
  late _PartitaRepositoryFinto partite;
  late GestionePartecipazioneControl control;

  setUp(() {
    partecipazioni = _PartecipazioneRepositoryFinto();
    partite = _PartitaRepositoryFinto();
    control = GestionePartecipazioneControl(
      partecipazioneRepository: partecipazioni,
      partitaRepository: partite,
    );
  });

  /// Il server risponde a [risposta] con [esito] e il relativo stato.
  void serverRisponde(
    String risposta,
    String esito, {
    int? postiRimasti,
    String? statoPartita,
  }) => when(() => partecipazioni.registraRisposta(_partitaId, risposta))
      .thenAnswer(
        (_) async => (
          esito: esito,
          postiRimasti: postiRimasti,
          statoPartita: statoPartita,
        ),
      );

  /// Posti liberi mostrati con [confermate] presenze su 10 richieste.
  Future<int> postiLiberi(String stato, int confermate) {
    when(() => partite.findById(_partitaId))
        .thenAnswer((_) async => _partita(stato));
    when(() => partecipazioni.osservaPartecipazioni(_partitaId))
        .thenAnswer((_) => Stream.value(_confermate(confermate)));
    return control.osservaPostiDisponibili(_partitaId).first;
  }

  // Preparazione: partita Aperta 6/10, presenza gia' confermata dal Giocatore.
  // Esito atteso (TC_3.2_1): nessuna iscrizione duplicata, conteggio 6/10
  // (4 posti liberi), avviso.
  test('tc_3_2_1_presenza_gia_confermata_non_duplica', () async {
    serverRisponde(
      'conferma',
      'gia_confermata',
      postiRimasti: 4,
      statoPartita: StatoPartita.aperta,
    );

    await control.confermaPresenza(_partitaId);

    verify(() => partecipazioni.registraRisposta(_partitaId, 'conferma'))
        .called(1);
    expect(await postiLiberi(StatoPartita.aperta, 6), 4);
  });

  // Preparazione: partita Conclusa, il Giocatore preme «Ci sono».
  // Esito atteso (TC_3.2_2): errore, il Giocatore non risulta iscritto.
  test('tc_3_2_2_partita_conclusa_conferma_rifiutata', () async {
    serverRisponde('conferma', 'partita_non_aperta');

    await expectLater(
      control.confermaPresenza(_partitaId),
      throwsA(isA<PartitaNonApertaException>()),
    );
  });

  // Preparazione: partita Completa 10/10, il Giocatore preme «Ci sono».
  // Esito atteso (TC_3.2_3): "Partita al completo", nessuna iscrizione.
  test('tc_3_2_3_partita_completa_conferma_rifiutata', () async {
    serverRisponde(
      'conferma',
      'partita_al_completo',
      postiRimasti: 0,
      statoPartita: StatoPartita.completa,
    );

    await expectLater(
      control.confermaPresenza(_partitaId),
      throwsA(
        isA<PartitaAlCompletoException>().having(
          (PartitaAlCompletoException e) => e.message,
          'message',
          'Partita al completo',
        ),
      ),
    );
  });

  // Preparazione: partita Aperta 9/10, il Giocatore non ha ancora risposto.
  // Esito atteso (TC_3.2_4): RSVP registrato, 10/10 (0 posti liberi); il
  // passaggio a Completa lo fa il server (gestisci_rsvp).
  test('tc_3_2_4_ultima_conferma_registrata_partita_completa', () async {
    serverRisponde(
      'conferma',
      'confermata',
      postiRimasti: 0,
      statoPartita: StatoPartita.completa,
    );

    final esito = await control.confermaPresenza(_partitaId);

    verify(() => partecipazioni.registraRisposta(_partitaId, 'conferma'))
        .called(1);
    expect(esito.postiRimasti, 0);
    expect(esito.statoPartita, StatoPartita.completa);
    expect(await postiLiberi(StatoPartita.completa, 10), 0);
  });

  // Preparazione: partita Aperta 7/10, presenza gia' confermata dal Giocatore.
  // Esito atteso (TC_3.2_5): partecipazione rimossa, 6/10 (4 posti liberi).
  test('tc_3_2_5_ritiro_presenza_libera_un_posto', () async {
    serverRisponde(
      'ritiro',
      'ritirata',
      postiRimasti: 4,
      statoPartita: StatoPartita.aperta,
    );

    final esito = await control.ritiraPresenza(_partitaId);

    verify(() => partecipazioni.registraRisposta(_partitaId, 'ritiro'))
        .called(1);
    expect(esito.postiRimasti, 4);
    expect(esito.statoPartita, StatoPartita.aperta);
    expect(await postiLiberi(StatoPartita.aperta, 6), 4);
  });

  // Preparazione: partita Completa 10/10, presenza confermata dal Giocatore.
  // Esito atteso (TC_3.2_6): ritiro registrato, 9/10 (1 posto libero); il
  // ritorno ad Aperta lo fa il server (gestisci_rsvp).
  test('tc_3_2_6_ritiro_da_partita_completa_riapre_un_posto', () async {
    serverRisponde(
      'ritiro',
      'ritirata',
      postiRimasti: 1,
      statoPartita: StatoPartita.aperta,
    );

    final esito = await control.ritiraPresenza(_partitaId);

    verify(() => partecipazioni.registraRisposta(_partitaId, 'ritiro'))
        .called(1);
    expect(esito.postiRimasti, 1);
    expect(esito.statoPartita, StatoPartita.aperta);
    expect(await postiLiberi(StatoPartita.aperta, 9), 1);
  });
}
