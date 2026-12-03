// Test unitari di GestioneLegaControl per le scelte errate di RF_LEG_1 e RF_LEG_2.
// Input e oracoli derivano da C12_TCS, sez. 1.2.1 e 1.2.2.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/leghe/domain/gestione_lega_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';
import 'package:kickly/features/leghe/domain/lega_repository.dart';
import 'package:kickly/features/partite/domain/gestione_partita_control.dart';
import 'package:mocktail/mocktail.dart';

/// Repository mockato per isolare il Control dalla persistenza.
class _MockLegaRepository extends Mock implements LegaRepository {}

/// Control partita mockato, dipendenza non coinvolta nei casi di questo file.
class _MockGestionePartitaControl extends Mock
    implements GestionePartitaControl {}

/// Verifica i casi negativi di creazione, modifica e condivisione inviti.
void main() {
  const idLega = 'lega-test';
  const idGiocatore = 'giocatore-test';

  late _MockLegaRepository mockLegaRepository;
  late _MockGestionePartitaControl mockGestionePartitaControl;
  late GestioneLegaControl control;

  // Registra il valore fittizio necessario a mocktail per gli argomenti Lega.
  setUpAll(() {
    registerFallbackValue(
      const Lega(
        id: 'fallback-lega',
        nome: 'Lega fittizia',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
      ),
    );
  });

  // Prepara dipendenze mock isolate per ogni test.
  setUp(() {
    mockLegaRepository = _MockLegaRepository();
    mockGestionePartitaControl = _MockGestionePartitaControl();
    control = GestioneLegaControl(
      legaRepository: mockLegaRepository,
      gestionePartitaControl: mockGestionePartitaControl,
    );
  });

  /// Restituisce la lega esistente della TCS per i casi di modifica.
  Lega legaEsistente() => const Lega(
    id: idLega,
    nome: 'Amici del Calcetto',
    tipologiaMatch: TipologiaMatch.cinqueVsCinque,
    privacy: PrivacyLega.privata,
  );

  /// Prepara una lega esistente e la risposta di autorizzazione richiesta.
  void preparaModifica({required bool amministratore}) {
    when(() => mockLegaRepository.findById(idLega))
        .thenAnswer((_) async => legaEsistente());
    when(() => mockLegaRepository.isAmministratore(idLega, idGiocatore))
        .thenAnswer((_) async => amministratore);
  }

  // TC_2.1_1: il nome vuoto non rientra nei limiti ammessi dalla TCS.
  test('tc_2_1_1_nome_vuoto_blocca_creazione', () async {
    await expectLater(
      control.creaLega(
        nome: '',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<DatiLegaNonValidiException>().having(
          (exception) => exception.campo,
          'campo',
          DatiLegaNonValidiException.nome,
        ),
      ),
    );

    verifyNever(() => mockLegaRepository.createLega(any(), any()));
  });

  // TC_2.1_2: il nome Calcetto Giovedì Sera è già registrato.
  test('tc_2_1_2_nome_lega_gia_in_uso_blocca_creazione', () async {
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => true);

    await expectLater(
      control.creaLega(
        nome: 'Calcetto Giovedì Sera',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(isA<NomeLegaGiaInUsoException>()),
    );

    verify(() => mockLegaRepository.existsByNome(any())).called(1);
    verifyNever(() => mockLegaRepository.createLega(any(), any()));
  });

  // TC_2.1_3: nessuna tipologia di match è stata selezionata.
  test('tc_2_1_3_tipologia_match_non_selezionata_blocca_creazione', () async {
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => false);

    await expectLater(
      control.creaLega(
        nome: 'Amici del Calcetto',
        tipologiaMatch: '',
        privacy: PrivacyLega.pubblica,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<DatiLegaNonValidiException>().having(
          (exception) => exception.campo,
          'campo',
          DatiLegaNonValidiException.tipologiaMatch,
        ),
      ),
    );

    verifyNever(() => mockLegaRepository.createLega(any(), any()));
  });

  // TC_2.1_4: il livello di privacy non è stato selezionato.
  test('tc_2_1_4_privacy_non_selezionata_blocca_creazione', () async {
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => false);

    await expectLater(
      control.creaLega(
        nome: 'Amici del Calcetto',
        tipologiaMatch: TipologiaMatch.setteVsSette,
        privacy: '',
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<DatiLegaNonValidiException>().having(
          (exception) => exception.campo,
          'campo',
          DatiLegaNonValidiException.privacy,
        ),
      ),
    );

    verifyNever(() => mockLegaRepository.createLega(any(), any()));
  });

  // TC_2.1_7: un membro non amministratore non può modificare la lega.
  test('tc_2_1_7_giocatore_non_amministratore_non_modifica_lega', () async {
    preparaModifica(amministratore: false);

    await expectLater(
      control.modificaDettagliLega(
        idLega: idLega,
        nome: 'Amici del Calcetto',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(isA<OperazioneNonPermessaException>()),
    );

    verifyNever(() => mockLegaRepository.updateLega(any()));
  });

  // TC_2.1_8: il nome nuovo vuoto non viene salvato neanche dall'amministratore.
  test('tc_2_1_8_nome_nuovo_vuoto_blocca_modifica', () async {
    preparaModifica(amministratore: true);

    await expectLater(
      control.modificaDettagliLega(
        idLega: idLega,
        nome: '',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<DatiLegaNonValidiException>().having(
          (exception) => exception.campo,
          'campo',
          DatiLegaNonValidiException.nome,
        ),
      ),
    );

    verifyNever(() => mockLegaRepository.updateLega(any()));
  });

  // TC_2.1_9: il nuovo nome Calcetto Giovedì Sera appartiene già a un'altra lega.
  test('tc_2_1_9_nome_nuovo_gia_in_uso_blocca_modifica', () async {
    preparaModifica(amministratore: true);
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => true);

    await expectLater(
      control.modificaDettagliLega(
        idLega: idLega,
        nome: 'Calcetto Giovedì Sera',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(isA<NomeLegaGiaInUsoException>()),
    );

    verifyNever(() => mockLegaRepository.updateLega(any()));
  });

  // TC_2.2_1: un membro non amministratore non può generare inviti.
  test('tc_2_2_1_giocatore_non_amministratore_non_genera_inviti', () async {
    when(() => mockLegaRepository.isAmministratore(any(), any()))
        .thenAnswer((_) async => false);

    await expectLater(
      control.generaCodiceInvito(idLega: idLega, idGiocatore: idGiocatore),
      throwsA(isA<CondivisioneInvitoNonPermessaException>()),
    );

    verifyNever(() => mockLegaRepository.updateLega(any()));
  });
}
