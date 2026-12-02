// Test di unita' di RegistrazioneControl con AccountRepository mockato
// (mocktail), come prevede il Test Plan (C12_TP sez. 6 e 11.1.2, KCK-327).
// Un test per ogni test case di RF_ACC_2 (TC_1.2_1...11 di C12_TCS sez.
// 1.1.2): dati e oracoli vengono dalla TCS, non dal codice. Un test [error]
// verifica che il Control rifiuti i dati e che il repository non registri
// nulla; i test di ripresa dell'onboarding (E3) verificano il passo che il
// Control fa riproporre al nuovo accesso.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/utenza/domain/account.dart';
import 'package:kickly/features/utenza/domain/account_repository.dart';
import 'package:kickly/features/utenza/domain/giocatore.dart';
import 'package:kickly/features/utenza/domain/registrazione_control.dart';
import 'package:kickly/features/utenza/domain/validatore_password.dart';
import 'package:mocktail/mocktail.dart';

/// AccountRepository finto: ogni test decide cosa restituisce o lancia.
class _AccountRepositoryFinto extends Mock implements AccountRepository {}

// Dati validi dei TC_1.2_* (C12_TCS sez. 1.1.2).
const String _nome = 'Marco';
const String _cognome = 'Rossi';
const String _email = 'marco.rossi@gmail.com';
const String _password = 'Kickly2026';
const int _eta = 26;
const String _idAccount = '00000000-0000-4000-8000-000000000101';

/// Giocatore registrato dopo la conferma del ruolo, con Player Card da
/// completare: e' lo stato in cui l'utente arriva alla schermata UI_4.
const Giocatore _giocatoreSenzaPlayerCard = Giocatore(
  id: _idAccount,
  ruoloAccount: RuoloAccount.giocatore,
  nome: _nome,
  cognome: _cognome,
  email: _email,
  eta: _eta,
  statoAccount: StatoAccount.attivo,
  statoOnboarding: StatoOnboarding.inCorso,
  preferenzeNotifiche: '{}',
);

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

  setUpAll(() => registerFallbackValue(_giocatoreSenzaPlayerCard));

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

  // Preparazione: Nome di 31 caratteri (LN1).
  // Esito atteso (TC_1.2_1, UC_ACC_1 E2): errore sul Nome, nessun account.
  test('tc_1_2_1_nome_oltre_30_caratteri_non_registra', () async {
    await expectLater(
      registra(nome: 'Mariaimmacolataaddoloratagiusep'),
      throwsA(_erroreSulCampo('nome')),
    );
    nessunAccountCreato();
  });

  // Preparazione: Cognome vuoto (LC1).
  // Esito atteso (TC_1.2_2, UC_ACC_1 E2): errore sul Cognome, nessun account.
  test('tc_1_2_2_cognome_vuoto_non_registra', () async {
    await expectLater(
      registra(cognome: ''),
      throwsA(_erroreSulCampo('cognome')),
    );
    nessunAccountCreato();
  });

  // Preparazione: email senza @ (FE1).
  // Esito atteso (TC_1.2_3, UC_ACC_1 E2): errore sull'Email prima di creare
  // l'account.
  test('tc_1_2_3_email_senza_chiocciola_non_registra', () async {
    await expectLater(
      registra(email: 'marco.rossi.gmail.com'),
      throwsA(_erroreSulCampo('email')),
    );
    nessunAccountCreato();
  });

  // Preparazione: esiste gia' un account con marco.rossi@gmail.com (UE1): il
  // servizio di autenticazione lo segnala al repository.
  // Esito atteso (TC_1.2_4, UC_ACC_1 E1): errore "email gia' registrata",
  // nessun nuovo account.
  test('tc_1_2_4_email_gia_registrata_errore_e1', () async {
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

  // Preparazione: password "Kick26" di 6 caratteri (FP1).
  // Esito atteso (TC_1.2_5, UC_ACC_1 E2): password debole, nessun account.
  test('tc_1_2_5_password_di_6_caratteri_debole', () async {
    await expectLater(
      registra(password: 'Kick26'),
      throwsA(isA<PasswordDeboleException>()),
    );
    nessunAccountCreato();
  });

  // Preparazione: eta' 13, sotto il minimo di 14 anni (VE1).
  // Esito atteso (TC_1.2_6, UC_ACC_1 E2): errore sull'Eta', nessun account.
  test('tc_1_2_6_eta_13_non_valida', () async {
    await expectLater(registra(eta: 13), throwsA(_erroreSulCampo('età')));
    nessunAccountCreato();
  });

  // Preparazione: account creato, ruolo mai confermato (SR1); l'utente
  // riapre l'app e accede.
  // Esito atteso (TC_1.2_7, UC_ACC_1 E3): niente dashboard, si ripropone la
  // scelta del ruolo.
  test('tc_1_2_7_ruolo_non_confermato_riprende_scelta_ruolo', () async {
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

    expect(
      await control.passoOnboardingDaRiprendere(),
      PassoOnboarding.sceltaRuolo,
    );
  });

  // Preparazione: Giocatore senza ruolo preferito in campo, piede Destro
  // (RC1).
  // Esito atteso (TC_1.2_8): la Player Card non viene salvata.
  test('tc_1_2_8_ruolo_in_campo_mancante_player_card_non_salvata', () async {
    await expectLater(
      control.salvaPlayerCard(
        _idAccount,
        ruoloPreferitoInCampo: null,
        piedeDominante: 'Destro',
      ),
      throwsA(isA<AppException>()),
    );
    verifyNever(() => repository.completaOnboardingGiocatore(any()));
  });

  // Preparazione: Giocatore Centrocampista senza piede dominante (PD1).
  // Esito atteso (TC_1.2_9): la Player Card non viene salvata.
  test('tc_1_2_9_piede_dominante_mancante_player_card_non_salvata', () async {
    await expectLater(
      control.salvaPlayerCard(
        _idAccount,
        ruoloPreferitoInCampo: 'Centrocampista',
        piedeDominante: null,
      ),
      throwsA(isA<AppException>()),
    );
    verifyNever(() => repository.completaOnboardingGiocatore(any()));
  });

  // Preparazione: account e ruolo Giocatore registrati, Player Card mai
  // salvata (SPC1); l'utente riapre l'app e accede.
  // Esito atteso (TC_1.2_10, UC_ACC_1 E3): niente dashboard, si ripropone la
  // configurazione della Player Card.
  test('tc_1_2_10_player_card_non_salvata_riprende_player_card', () async {
    when(() => repository.idAccountAutenticato()).thenReturn(_idAccount);
    when(() => repository.findById(_idAccount))
        .thenAnswer((_) async => _giocatoreSenzaPlayerCard);

    expect(
      await control.passoOnboardingDaRiprendere(),
      PassoOnboarding.playerCard,
    );
  });

  // Preparazione: dati validi, ruolo Giocatore, Centrocampista, piede Destro.
  // Esito atteso (TC_1.2_11, UC_ACC_1 passo 9): account creato, ruolo
  // Giocatore definitivo, Player Card salvata e onboarding completato, cioe'
  // al prossimo accesso si va alla dashboard.
  test('tc_1_2_11_registrazione_completa', () async {
    when(() => repository.salvaRuolo(any(), any())).thenAnswer((_) async {});
    when(() => repository.findById(_idAccount))
        .thenAnswer((_) async => _giocatoreSenzaPlayerCard);
    when(() => repository.completaOnboardingGiocatore(any())).thenAnswer(
      (Invocation invocazione) async =>
          invocazione.positionalArguments.first as Giocatore,
    );

    final String id = await registra();
    await control.confermaRuolo(id);
    final Giocatore giocatore = await control.salvaPlayerCard(
      id,
      ruoloPreferitoInCampo: 'Centrocampista',
      piedeDominante: 'Destro',
    );

    verify(() => repository.registra(_email, _password, _nome, _cognome, _eta))
        .called(1);
    verify(() => repository.salvaRuolo(_idAccount, RuoloAccount.giocatore))
        .called(1);
    expect(giocatore.ruoloAccount, RuoloAccount.giocatore);
    expect(giocatore.ruoloPreferitoInCampo, 'Centrocampista');
    expect(giocatore.piedeDominante, 'Destro');
    expect(giocatore.statoOnboarding, StatoOnboarding.completato);
    expect(
      await control.passoOnboardingDaRiprendere(giocatore),
      PassoOnboarding.nessuno,
    );
  });
}
