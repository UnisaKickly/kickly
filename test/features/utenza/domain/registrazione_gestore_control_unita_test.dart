// Test di unita' di RegistrazioneControl per la registrazione del Gestore del
// Campo (RF_ACC_1), con AccountRepository mockato (mocktail), come prevede il
// Test Plan (C12_TP sez. 6 e 11.1.1). Un test per ogni test case TC_1.1_*
// di C12_TCS sez. 1.1.1: dati e oracoli vengono dalla TCS, non dal codice.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/utenza/domain/account.dart';
import 'package:kickly/features/utenza/domain/account_repository.dart';
import 'package:kickly/features/utenza/domain/gestore_campo.dart';
import 'package:kickly/features/utenza/domain/registrazione_control.dart';
import 'package:kickly/features/utenza/domain/validatore_password.dart';
import 'package:mocktail/mocktail.dart';

/// AccountRepository finto: ogni test decide cosa restituisce o lancia.
class _AccountRepositoryFinto extends Mock implements AccountRepository {}

// Dati validi dei TC_1.1_* (C12_TCS sez. 1.1.1).
const String _nome = 'Luca';
const String _cognome = 'Esposito';
const String _email = 'arechi.gestione@gmail.com';
const String _password = 'Arechi2026';
const int _eta = 34;
const String _idAccount = '00000000-0000-4000-8000-000000000201';

/// Verifica un errore di registrazione segnalato sul campo [campo]: la TCS
/// chiede che l'errore sia "sul campo", quindi il messaggio deve nominarlo.
Matcher _erroreSulCampo(String campo) => isA<AppException>().having(
  (AppException errore) => errore.message.toLowerCase(),
  'messaggio',
  // Parola intera: "nome" non deve trovare "cognome".
  matches(RegExp('(^|[^a-z])$campo(\$|[^a-z])')),
);

void main() {
  late _AccountRepositoryFinto repository;
  late RegistrazioneControl control;

  setUpAll(() {
    registerFallbackValue(
      const GestoreCampo(
        id: _idAccount,
        nome: _nome,
        cognome: _cognome,
        email: _email,
        eta: _eta,
        statoAccount: StatoAccount.attivo,
        statoOnboarding: StatoOnboarding.inCorso,
        preferenzeNotifiche: '{}',
      ),
    );
  });

  setUp(() {
    repository = _AccountRepositoryFinto();
    control = RegistrazioneControl(accountRepository: repository);
    when(() => repository.registra(any(), any(), any(), any(), any()))
        .thenAnswer((_) async => _idAccount);
  });

  /// Registra con i dati validi della TCS, sostituendo solo quelli indicati.
  Future<String> registra({
    String nome = _nome,
    String cognome = _cognome,
    String email = _email,
    String password = _password,
    int eta = _eta,
  }) => control.registra(
    nome: nome,
    cognome: cognome,
    email: email,
    password: password,
    eta: eta,
  );

  /// Verifica che nessun account sia stato creato.
  void nessunAccountCreato() =>
      verifyNever(() => repository.registra(any(), any(), any(), any(), any()));

  // Preparazione: Nome lasciato vuoto.
  // Esito atteso (TC_1.1_1, UC_ACC_1 E2): errore sul Nome, nessun account.
  test('tc_1_1_1_nome_vuoto_non_registra', () async {
    await expectLater(registra(nome: ''), throwsA(_erroreSulCampo('nome')));
    nessunAccountCreato();
  });

  // Preparazione: Cognome "Esposito-Capuano-De-Santis-Rava" (31 caratteri).
  // Esito atteso (TC_1.1_2, UC_ACC_1 E2): errore sul Cognome, nessun account.
  test('tc_1_1_2_cognome_di_31_caratteri_non_registra', () async {
    await expectLater(
      registra(cognome: 'Esposito-Capuano-De-Santis-Rava'),
      throwsA(_erroreSulCampo('cognome')),
    );
    nessunAccountCreato();
  });

  // Preparazione: email "arechi.gestione@gmail", senza dominio di primo
  // livello.
  // Esito atteso (TC_1.1_3, UC_ACC_1 E2): errore sull'Email, nessun account.
  test('tc_1_1_3_email_senza_dominio_non_registra', () async {
    await expectLater(
      registra(email: 'arechi.gestione@gmail'),
      throwsA(_erroreSulCampo('email')),
    );
    nessunAccountCreato();
  });

  // Preparazione: esiste gia' un account con arechi.gestione@gmail.com: il
  // servizio di autenticazione lo segnala al repository.
  // Esito atteso (TC_1.1_4, UC_ACC_1 E1): errore "email gia' registrata",
  // nessun nuovo account.
  test('tc_1_1_4_email_gia_registrata_errore_e1', () async {
    when(() => repository.registra(any(), any(), any(), any(), any()))
        .thenThrow(
          AppException(
            message: 'Email gia\' registrata',
            code: AccountRepository.codiceEmailGiaRegistrata,
          ),
        );

    await expectLater(
      registra(),
      throwsA(
        isA<AppException>().having(
          (AppException errore) => errore.code,
          'code',
          AccountRepository.codiceEmailGiaRegistrata,
        ),
      ),
    );
    verifyNever(() => repository.salvaRuolo(any(), any()));
  });

  // Preparazione: password "calcetto" (8 caratteri, nessuna maiuscola e
  // nessun numero).
  // Esito atteso (TC_1.1_5, UC_ACC_1 E2): password debole, nessun account.
  test('tc_1_1_5_password_senza_maiuscola_e_numero_debole', () async {
    await expectLater(
      registra(password: 'calcetto'),
      throwsA(isA<PasswordDeboleException>()),
    );
    nessunAccountCreato();
  });

  // Preparazione: eta' 121, sopra il massimo di 120 anni.
  // Esito atteso (TC_1.1_6, UC_ACC_1 E2): errore sull'Eta', nessun account.
  test('tc_1_1_6_eta_121_non_valida', () async {
    await expectLater(registra(eta: 121), throwsA(_erroreSulCampo('età')));
    nessunAccountCreato();
  });

  // Preparazione: account creato, ruolo mai confermato; l'utente chiude l'app
  // e al nuovo accesso il Control riprende l'onboarding.
  // Esito atteso (TC_1.1_7, UC_ACC_1 E3): niente dashboard, si ripropone la
  // scelta del ruolo.
  test('tc_1_1_7_ruolo_non_confermato_riprende_scelta_ruolo', () async {
    when(() => repository.idAccountAutenticato()).thenReturn(_idAccount);
    when(() => repository.findById(_idAccount)).thenAnswer(
      (_) async => const Account(
        id: _idAccount,
        nome: _nome,
        cognome: _cognome,
        email: _email,
        eta: _eta,
        statoAccount: StatoAccount.attivo,
        statoOnboarding: StatoOnboarding.inCorso,
        preferenzeNotifiche: '{}',
      ),
    );

    final String id = await registra();

    expect(id, _idAccount);
    expect(
      await control.passoOnboardingDaRiprendere(),
      PassoOnboarding.sceltaRuolo,
    );
  });

  // Preparazione: account appena creato con i dati della TCS, ruolo non
  // ancora scelto; in UI_3 l'utente seleziona «Gestore del campo» e preme
  // «Conferma ruolo».
  // Esito atteso (TC_1.1_8, UC_ACC_1 A1): il ruolo Gestore del Campo e'
  // registrato in modo definitivo e l'onboarding e' chiuso (D11), quindi non
  // c'e' alcun passo da riprendere e non serve la Player Card: si apre la
  // configurazione della struttura (UI_GES_1).
  test('tc_1_1_8_conferma_ruolo_gestore_chiude_onboarding', () async {
    when(() => repository.salvaRuolo(any(), any())).thenAnswer((_) async {});
    when(() => repository.findById(_idAccount)).thenAnswer(
      (_) async => const Account(
        id: _idAccount,
        ruoloAccount: RuoloAccount.gestoreCampo,
        nome: _nome,
        cognome: _cognome,
        email: _email,
        eta: _eta,
        statoAccount: StatoAccount.attivo,
        statoOnboarding: StatoOnboarding.inCorso,
        preferenzeNotifiche: '{}',
      ),
    );
    when(() => repository.completaOnboardingGestore(any())).thenAnswer(
      (Invocation invocazione) async =>
          invocazione.positionalArguments.first as GestoreCampo,
    );

    final String id = await registra();
    await control.confermaRuolo(id, ruolo: RuoloAccount.gestoreCampo);

    verify(() => repository.salvaRuolo(_idAccount, RuoloAccount.gestoreCampo))
        .called(1);
    final GestoreCampo salvato =
        verify(() => repository.completaOnboardingGestore(captureAny()))
                .captured
                .single
            as GestoreCampo;
    expect(salvato.id, _idAccount);
    expect(salvato.ruoloAccount, RuoloAccount.gestoreCampo);
    expect(salvato.statoOnboarding, StatoOnboarding.completato);
    expect(salvato.idAccountPagamenti, isNull);
    expect(
      await control.passoOnboardingDaRiprendere(salvato),
      PassoOnboarding.nessuno,
    );
  });
}
