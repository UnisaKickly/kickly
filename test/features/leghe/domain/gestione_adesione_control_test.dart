// Test unitari di GestioneAdesioneControl per i test case di RF_LEG_2.
// Gli esiti attesi e i dati derivano da C12_TCS, sez. 1.2.2.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/leghe/domain/gestione_adesione_control.dart';
import 'package:kickly/features/leghe/domain/gestione_lega_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';
import 'package:kickly/features/leghe/domain/lega_repository.dart';
import 'package:mocktail/mocktail.dart';

/// Repository mockato per isolare il Control dai servizi di persistenza.
class _LegaRepositoryMock extends Mock implements LegaRepository {}

/// Esegue i casi di adesione tramite codice, link e accesso diretto.
void main() {
  const idGiocatore = 'giocatore-test';
  const idLega = 'lega-test';
  const codiceInvito = 'KCK2A2B2';

  late _LegaRepositoryMock legaRepository;
  late GestioneAdesioneControl control;

  // Crea un Control indipendente per ogni caso, usando solo il repository mock.
  setUp(() {
    legaRepository = _LegaRepositoryMock();
    control = GestioneAdesioneControl(legaRepository: legaRepository);
  });

  /// Prepara la lega fittizia usata per gli inviti attivi della TCS.
  Lega legaConInvito({
    String nome = 'Amici del Calcetto',
    String privacy = PrivacyLega.privata,
  }) => Lega(
    id: idLega,
    nome: nome,
    tipologiaMatch: TipologiaMatch.cinqueVsCinque,
    privacy: privacy,
    codiceInvito: codiceInvito,
    scadenzaCodiceInvito: DateTime.utc(2027),
  );

  /// Simula una lega attiva e l'appartenenza già esistente del giocatore.
  void giocatoreGiaMembro(Lega lega) {
    when(() => legaRepository.findByCodiceInvito(codiceInvito))
        .thenAnswer((_) async => lega);
    when(() => legaRepository.findById(idLega)).thenAnswer((_) async => lega);
    when(() => legaRepository.findByGiocatore(idGiocatore))
        .thenAnswer((_) async => [lega]);
  }

  // TC_2.2_3: formato non alfanumerico; la richiesta deve fermarsi prima del repository.
  test('tc_2_2_3_formato_codice_non_valido_blocca_adesione', () async {
    await expectLater(
      control.uniscitiConCodice(codiceInvito: '@@@', idGiocatore: idGiocatore),
      throwsA(isA<CodiceInvitoFormatoNonValidoException>()),
    );

    verifyNever(() => legaRepository.findByCodiceInvito(any()));
    verifyNever(() => legaRepository.uniscitiConCodice(any(), any()));
  });

  // TC_2.2_4: il codice KCK9Z9Z9 è inesistente o scaduto.
  test('tc_2_2_4_codice_inesistente_blocca_adesione', () async {
    when(() => legaRepository.uniscitiConCodice('KCK9Z9Z9', idGiocatore))
        .thenAnswer((_) => Future<Lega>.error(CodiceInvitoScadutoException()));

    await expectLater(
      control.uniscitiConCodice(
        codiceInvito: 'KCK9Z9Z9',
        idGiocatore: idGiocatore,
      ),
      throwsA(isA<CodiceInvitoScadutoException>()),
    );

    verify(() => legaRepository.uniscitiConCodice('KCK9Z9Z9', idGiocatore))
        .called(1);
  });

  // TC_2.2_5: l'invito è attivo ma il giocatore è già membro della lega.
  test('tc_2_2_5_giocatore_gia_membro_non_aderisce_con_codice', () async {
    final lega = legaConInvito();
    when(() => legaRepository.findByCodiceInvito(codiceInvito))
        .thenAnswer((_) async => lega);
    when(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .thenAnswer((_) => Future<Lega>.error(GiocatoreGiaMembroException()));

    await expectLater(
      control.uniscitiConCodice(
        codiceInvito: codiceInvito,
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<GiocatoreGiaMembroException>().having(
          (GiocatoreGiaMembroException errore) => errore.message,
          'message',
          "Sei gia' membro della lega \"Amici del Calcetto\"",
        ),
      ),
    );

    verify(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .called(1);
    verify(() => legaRepository.findByCodiceInvito(codiceInvito)).called(1);
  });

  // TC_2.2_6: con un codice valido il giocatore non ancora membro aderisce.
  test('tc_2_2_6_codice_valido_registra_adesione', () async {
    when(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .thenAnswer((_) async => legaConInvito());

    final lega = await control.uniscitiConCodice(
      codiceInvito: codiceInvito,
      idGiocatore: idGiocatore,
    );

    // La lega restituita e' quella che la schermata apre dopo l'adesione.
    expect(lega.id, idLega);
    expect(lega.nome, 'Amici del Calcetto');
    verify(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .called(1);
  });

  // TC_2.2_7: il link con codice expired99 non e' valido o e' scaduto. Resta il
  // codice della TCS; solo l'indirizzo e' quello dell'app (autorizzato dai PM).
  test('tc_2_2_7_link_scaduto_blocca_adesione', () async {
    await expectLater(
      control.uniscitiConLink(
        linkInvito: '$indirizzoBaseInvito#/lega/invito/expired99',
        idGiocatore: idGiocatore,
      ),
      throwsA(isA<LinkInvitoNonValidoException>()),
    );

    verifyNever(() => legaRepository.uniscitiConCodice(any(), any()));
    verifyNever(() => legaRepository.aggiungiMembro(any(), any()));
  });

  // TC_2.2_8: il giocatore già membro non si iscrive di nuovo tramite link attivo.
  test('tc_2_2_8_giocatore_gia_membro_non_aderisce_con_link', () async {
    final lega = legaConInvito();
    when(() => legaRepository.findByCodiceInvito(codiceInvito))
        .thenAnswer((_) async => lega);
    when(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .thenAnswer((_) => Future<Lega>.error(GiocatoreGiaMembroException()));

    await expectLater(
      control.uniscitiConLink(
        linkInvito: '$indirizzoBaseInvito#/lega/invito/$codiceInvito',
        idGiocatore: idGiocatore,
      ),
      throwsA(
        isA<GiocatoreGiaMembroException>().having(
          (GiocatoreGiaMembroException errore) => errore.message,
          'message',
          "Sei gia' membro della lega \"Amici del Calcetto\"",
        ),
      ),
    );

    verify(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .called(1);
    verify(() => legaRepository.findByCodiceInvito(codiceInvito)).called(1);
    verifyNever(() => legaRepository.aggiungiMembro(any(), any()));
  });

  // TC_2.2_9: con un link attivo il giocatore non ancora membro entra nella lega.
  test('tc_2_2_9_link_valido_registra_adesione', () async {
    when(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .thenAnswer((_) async => legaConInvito());

    final lega = await control.uniscitiConLink(
      linkInvito: '$indirizzoBaseInvito#/lega/invito/$codiceInvito',
      idGiocatore: idGiocatore,
    );

    expect(lega.id, idLega);
    expect(lega.nome, 'Amici del Calcetto');
    verify(() => legaRepository.uniscitiConCodice(codiceInvito, idGiocatore))
        .called(1);
  });

  // TC_2.2_10: il giocatore già membro ripete l'accesso diretto alla lega pubblica.
  test(
    'tc_2_2_10_giocatore_gia_membro_non_riaderisce_alla_lega_pubblica',
    () async {
      final lega = legaConInvito(
        nome: 'Torneo Domenica Salerno',
        privacy: PrivacyLega.pubblica,
      );
      giocatoreGiaMembro(lega);

      await expectLater(
        control.accediDirettamente(idLega: idLega, idGiocatore: idGiocatore),
        throwsA(isA<GiocatoreGiaMembroException>()),
      );

      verify(() => legaRepository.findByGiocatore(idGiocatore)).called(1);
      verifyNever(() => legaRepository.aggiungiMembro(any(), any()));
    },
  );

  // TC_2.2_11: il giocatore non membro si iscrive subito alla lega pubblica.
  test('tc_2_2_11_lega_pubblica_iscrive_il_giocatore', () async {
    final pubblica = legaConInvito(
      nome: 'Torneo Domenica Salerno',
      privacy: PrivacyLega.pubblica,
    );
    when(() => legaRepository.findById(idLega))
        .thenAnswer((_) async => pubblica);
    when(() => legaRepository.findByGiocatore(idGiocatore))
        .thenAnswer((_) async => []);
    when(() => legaRepository.aggiungiMembro(idLega, idGiocatore))
        .thenAnswer((_) async {});

    final lega = await control.accediDirettamente(
      idLega: idLega,
      idGiocatore: idGiocatore,
    );

    expect(lega.nome, 'Torneo Domenica Salerno');
    verify(() => legaRepository.aggiungiMembro(idLega, idGiocatore)).called(1);
  });
}
