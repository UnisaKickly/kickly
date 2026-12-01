// Test di KCK-276: visualizzaMembri restituisce anche nome e cognome dei
// membri (card "Membri iscritti" del mock-up UI_LEG_3), letti dal repository
// con un'unica chiamata. I test frame TF_LEG_19-23 restano nel file
// gestione_lega_control_membri_test.dart. Si usa solo il repository in memoria.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/leghe/data/in_memory_lega_repository.dart';
import 'package:kickly/features/leghe/domain/gestione_lega_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';

void main() {
  const idAmministratore = '00000000-0000-4000-8000-000000000301';
  const idMembro = '00000000-0000-4000-8000-000000000302';
  const idEsterno = '00000000-0000-4000-8000-000000000303';

  late InMemoryLegaRepository repository;
  late GestioneLegaControl control;
  late String idLega;

  setUp(() async {
    repository = InMemoryLegaRepository(
      anagrafica: {
        idAmministratore: (nome: 'Marco', cognome: 'Verdi'),
        idMembro: (nome: 'Anna', cognome: 'Bianchi'),
      },
    );
    control = GestioneLegaControl(legaRepository: repository);
    final Lega lega = await control.creaLega(
      nome: 'Lega Nomi',
      tipologiaMatch: TipologiaMatch.cinqueVsCinque,
      privacy: PrivacyLega.privata,
      idGiocatore: idAmministratore,
    );
    idLega = lega.id;
    await repository.aggiungiMembro(idLega, idMembro);
  });

  // Preparazione: lega con un amministratore (Marco Verdi) e un membro
  // ordinario (Anna Bianchi). Esito atteso: il membro ordinario vede entrambi
  // con nome, cognome e ruolo, ordinati per cognome (UI_LEG_3, RF_LEG_4).
  test('visualizzaMembri restituisce nome, cognome e ruolo', () async {
    final membri = await control.visualizzaMembri(
      idLega: idLega,
      idGiocatore: idMembro,
    );

    expect(membri, [
      (
        idGiocatore: idMembro,
        nome: 'Anna',
        cognome: 'Bianchi',
        amministratore: false,
      ),
      (
        idGiocatore: idAmministratore,
        nome: 'Marco',
        cognome: 'Verdi',
        amministratore: true,
      ),
    ]);
  });

  // Preparazione: Giocatore che non e' membro della lega. Esito atteso: la
  // lista non gli viene mostrata (D17).
  test('visualizzaMembri rifiuta chi non e\' membro', () async {
    await expectLater(
      control.visualizzaMembri(idLega: idLega, idGiocatore: idEsterno),
      throwsA(isA<GestioneMembriNonPermessaException>()),
    );
  });
}
