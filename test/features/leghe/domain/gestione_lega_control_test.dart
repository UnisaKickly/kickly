// Test unitari di GestioneLegaControl per i test case di RF_LEG_1 e RF_LEG_2.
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

/// Verifica creazione, modifica e condivisione degli inviti di una lega.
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

  // TC_2.1_1 (oracolo): il messaggio per il nome vuoto segnala i limiti da 1 a
  // 30 caratteri (KCK-365).
  test('tc_2_1_1_messaggio_nome_vuoto_indica_limiti_1_30', () async {
    await expectLater(
      control.creaLega(
        nome: '',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<DatiLegaNonValidiException>().having(
          (exception) => exception.message,
          'message',
          allOf(contains('tra 1 e 30'), contains('caratteri')),
        ),
      ),
    );
  });

  // Copertura aggiuntiva dell'oracolo sui limiti massimi del nome.
  test('tc_2_1_1_nome_oltre_30_indica_limiti_1_30', () async {
    await expectLater(
      control.creaLega(
        nome: List<String>.filled(31, 'x').join(),
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<DatiLegaNonValidiException>().having(
          (exception) => exception.message,
          'message',
          allOf(contains('tra 1 e 30'), contains('caratteri')),
        ),
      ),
    );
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

  // TC_2.1_2 (oracolo): il messaggio invita a scegliere un nome univoco
  // (KCK-374).
  test('tc_2_1_2_messaggio_nome_in_uso_invita_nome_univoco', () async {
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => true);

    await expectLater(
      control.creaLega(
        nome: 'Calcetto Giovedì Sera',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<NomeLegaGiaInUsoException>().having(
          (exception) => exception.message,
          'message',
          contains('univoc'),
        ),
      ),
    );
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

  /// Codice d'invito valido secondo D29: 8 caratteri senza 0/O e 1/I.
  final formatoCodice = RegExp(r'^[ABCDEFGHJKLMNPQRSTUVWXYZ23456789]{8}$');

  /// Prepara una creazione che va a buon fine: nome libero, codice mai usato e
  /// repository che restituisce la lega salvata con l'id assegnato dal DB.
  void preparaCreazione() {
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => false);
    when(() => mockLegaRepository.findByCodiceInvito(any()))
        .thenAnswer((_) async => null);
    when(() => mockLegaRepository.createLega(any(), any()))
        .thenAnswer((invocation) async {
          final richiesta = invocation.positionalArguments.first as Lega;
          return Lega(
            id: idLega,
            nome: richiesta.nome,
            tipologiaMatch: richiesta.tipologiaMatch,
            privacy: richiesta.privacy,
            codiceInvito: richiesta.codiceInvito,
            scadenzaCodiceInvito: richiesta.scadenzaCodiceInvito,
          );
        });
  }

  /// Controlla che la lega sia stata salvata una sola volta, con il creatore
  /// come Amministratore (secondo argomento di createLega, D23).
  Lega legaSalvata() =>
      verify(() => mockLegaRepository.createLega(captureAny(), idGiocatore))
              .captured
              .single
          as Lega;

  // TC_2.1_5: dati validi, la lega privata viene creata con un codice d'invito.
  test('tc_2_1_5_dati_validi_creano_lega_privata', () async {
    preparaCreazione();

    final lega = await control.creaLega(
      nome: 'Amici del Calcetto',
      tipologiaMatch: TipologiaMatch.cinqueVsCinque,
      privacy: PrivacyLega.privata,
      idGiocatore: idGiocatore,
    );

    final salvata = legaSalvata();
    expect(salvata.nome, 'Amici del Calcetto');
    expect(salvata.tipologiaMatch, TipologiaMatch.cinqueVsCinque);
    expect(salvata.privacy, PrivacyLega.privata);
    expect(salvata.codiceInvito, matches(formatoCodice));
    expect(lega.codiceInvito, salvata.codiceInvito);
    // L'univocita' del codice si verifica prima di salvarlo.
    verify(() => mockLegaRepository.findByCodiceInvito(salvata.codiceInvito!))
        .called(1);
  });

  // TC_2.1_6: la lega pubblica viene creata e salvata come Pubblica. La
  // visibilita' nella ricerca e l'accesso diretto (UC_LEG_1 A1) dipendono da
  // questo valore: la ricerca e' del repository, l'accesso diretto e'
  // verificato da TC_2.2_11.
  test('tc_2_1_6_dati_validi_creano_lega_pubblica', () async {
    preparaCreazione();

    final lega = await control.creaLega(
      nome: 'Calcio Aperto Salerno',
      tipologiaMatch: TipologiaMatch.setteVsSette,
      privacy: PrivacyLega.pubblica,
      idGiocatore: idGiocatore,
    );

    final salvata = legaSalvata();
    expect(salvata.nome, 'Calcio Aperto Salerno');
    expect(salvata.tipologiaMatch, TipologiaMatch.setteVsSette);
    expect(salvata.privacy, PrivacyLega.pubblica);
    expect(salvata.codiceInvito, matches(formatoCodice));
    expect(lega.privacy, PrivacyLega.pubblica);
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

  // TC_2.1_8 (oracolo): anche in modifica il messaggio per il nome vuoto
  // segnala i limiti da 1 a 30 caratteri (KCK-365).
  test('tc_2_1_8_messaggio_nome_nuovo_vuoto_indica_limiti_1_30', () async {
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
          (exception) => exception.message,
          'message',
          allOf(contains('tra 1 e 30'), contains('caratteri')),
        ),
      ),
    );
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

  // TC_2.1_9 (oracolo): anche in modifica il messaggio invita a scegliere un
  // nome univoco (KCK-374).
  test('tc_2_1_9_messaggio_nome_in_uso_invita_nome_univoco', () async {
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
      throwsA(
        isA<NomeLegaGiaInUsoException>().having(
          (exception) => exception.message,
          'message',
          contains('univoc'),
        ),
      ),
    );
  });

  // TC_2.1_10: l'amministratore salva un nome nuovo non ancora registrato.
  test('tc_2_1_10_nome_nuovo_valido_viene_salvato', () async {
    preparaModifica(amministratore: true);
    when(() => mockLegaRepository.existsByNome(any()))
        .thenAnswer((_) async => false);
    when(() => mockLegaRepository.updateLega(any())).thenAnswer(
      (invocation) async => invocation.positionalArguments.first as Lega,
    );

    final lega = await control.modificaDettagliLega(
      idLega: idLega,
      nome: 'Amici del Giovedì',
      tipologiaMatch: TipologiaMatch.cinqueVsCinque,
      privacy: PrivacyLega.privata,
      idGiocatore: idGiocatore,
    );

    final salvata =
        verify(() => mockLegaRepository.updateLega(captureAny()))
                .captured
                .single
            as Lega;
    expect(salvata.id, idLega);
    expect(salvata.nome, 'Amici del Giovedì');
    // La lega restituita e' quella che la dashboard mostra aggiornata.
    expect(lega.nome, 'Amici del Giovedì');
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

  // TC_2.2_2: l'amministratore genera un nuovo codice e il relativo link. La
  // TCS non dice se esiste gia' un codice: si parte da uno scaduto, perche' un
  // codice ancora valido viene riusato e non se ne genererebbe uno nuovo.
  test('tc_2_2_2_amministratore_genera_codice_e_link', () async {
    when(() => mockLegaRepository.isAmministratore(idLega, idGiocatore))
        .thenAnswer((_) async => true);
    when(() => mockLegaRepository.findById(idLega)).thenAnswer(
      (_) async => Lega(
        id: idLega,
        nome: 'Amici del Calcetto',
        tipologiaMatch: TipologiaMatch.cinqueVsCinque,
        privacy: PrivacyLega.privata,
        codiceInvito: 'KCK2A2B2',
        scadenzaCodiceInvito: DateTime.utc(2020),
      ),
    );
    when(() => mockLegaRepository.findByCodiceInvito(any()))
        .thenAnswer((_) async => null);
    when(() => mockLegaRepository.updateLega(any())).thenAnswer(
      (invocation) async => invocation.positionalArguments.first as Lega,
    );

    final link = await control.generaLinkInvito(
      idLega: idLega,
      idGiocatore: idGiocatore,
    );

    final salvata =
        verify(() => mockLegaRepository.updateLega(captureAny()))
                .captured
                .single
            as Lega;
    expect(salvata.id, idLega);
    expect(salvata.codiceInvito, matches(formatoCodice));
    expect(salvata.codiceInvito, isNot('KCK2A2B2'));
    expect(link, '$indirizzoBaseInvito#/lega/invito/${salvata.codiceInvito}');
    // Univocita' del nuovo codice.
    verify(() => mockLegaRepository.findByCodiceInvito(salvata.codiceInvito!))
        .called(1);
  });
}
