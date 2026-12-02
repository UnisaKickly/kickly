// Test di unita' di AutenticazioneControl con AccountRepository mockato
// (mocktail), come prevede il Test Plan (C12_TP sez. 6 e 11.1.3, KCK-327).
// Un test per ogni test case di RF_ACC_3 (TC_1.3_1...5 di C12_TCS sez.
// 1.1.3): dati e oracoli vengono dalla TCS, non dal codice.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/utenza/domain/account.dart';
import 'package:kickly/features/utenza/domain/account_repository.dart';
import 'package:kickly/features/utenza/domain/autenticazione_control.dart';
import 'package:kickly/features/utenza/domain/giocatore.dart';
import 'package:mocktail/mocktail.dart';

/// AccountRepository finto: ogni test decide cosa restituisce o lancia.
class _AccountRepositoryFinto extends Mock implements AccountRepository {}

// Account dei TC_1.3_* (C12_TCS sez. 1.1.3): Giocatore con onboarding
// completato.
const String _email = 'marco.rossi@gmail.com';
const String _password = 'Kickly2026';
const String _idAccount = '00000000-0000-4000-8000-000000000102';

const Giocatore _marcoRossi = Giocatore(
  id: _idAccount,
  ruoloAccount: RuoloAccount.giocatore,
  nome: 'Marco',
  cognome: 'Rossi',
  email: _email,
  eta: 26,
  statoAccount: StatoAccount.attivo,
  statoOnboarding: StatoOnboarding.completato,
  preferenzeNotifiche: '{}',
  ruoloPreferitoInCampo: 'Centrocampista',
  piedeDominante: 'Destro',
);

void main() {
  late _AccountRepositoryFinto repository;
  late AutenticazioneControl control;

  setUp(() {
    repository = _AccountRepositoryFinto();
    control = AutenticazioneControl(accountRepository: repository);
  });

  /// Fa rifiutare le credenziali dal servizio di autenticazione, come per
  /// un'email non registrata o una password errata.
  void credenzialiRifiutate() => when(() => repository.accedi(any(), any()))
      .thenThrow(
        AppException(
          message: 'Credenziali non valide',
          code: AccountRepository.codiceCredenzialiNonValide,
        ),
      );

  // Preparazione: email "marco.rossi@gmail" senza dominio di primo livello
  // (FE1).
  // Esito atteso (TC_1.3_1): errore sul campo Email, l'utente non viene
  // autenticato.
  test('tc_1_3_1_email_senza_dominio_errore_sul_campo', () async {
    await expectLater(
      control.login('marco.rossi@gmail', _password),
      throwsA(
        isA<AppException>().having(
          (AppException errore) => errore.message.toLowerCase(),
          'messaggio',
          contains('email'),
        ),
      ),
    );
    verifyNever(() => repository.accedi(any(), any()));
  });

  // Preparazione: giulia.bianchi@gmail.com non e' associata a nessun account
  // (RE1).
  // Esito atteso (TC_1.3_2, D16): messaggio generico di credenziali non
  // valide, senza dire quale dato e' errato.
  test('tc_1_3_2_email_non_registrata_credenziali_non_valide', () async {
    credenzialiRifiutate();

    await expectLater(
      control.login('giulia.bianchi@gmail.com', _password),
      throwsA(isA<CredenzialiNonCorretteException>()),
    );
    verifyNever(() => repository.findById(any()));
  });

  // Preparazione: password "Kickly2025" diversa da quella dell'account (CP1).
  // Esito atteso (TC_1.3_3, D16): lo stesso messaggio generico del TC_1.3_2.
  test('tc_1_3_3_password_errata_credenziali_non_valide', () async {
    credenzialiRifiutate();

    Object? erroreEmailNonRegistrata;
    Object? errorePasswordErrata;
    try {
      await control.login('giulia.bianchi@gmail.com', _password);
    } on Object catch (errore) {
      erroreEmailNonRegistrata = errore;
    }
    try {
      await control.login(_email, 'Kickly2025');
    } on Object catch (errore) {
      errorePasswordErrata = errore;
    }

    expect(errorePasswordErrata, isA<CredenzialiNonCorretteException>());
    expect(
      (errorePasswordErrata! as AppException).message,
      (erroreEmailNonRegistrata! as AppException).message,
    );
    verifyNever(() => repository.findById(any()));
  });

  // Preparazione: credenziali corrette di marco.rossi@gmail.com (CP2).
  // Esito atteso (TC_1.3_4): l'utente e' autenticato e il Control restituisce
  // il suo Account, con cui la GUI apre la dashboard.
  test('tc_1_3_4_login_corretto', () async {
    when(() => repository.accedi(_email, _password))
        .thenAnswer((_) async => _idAccount);
    when(() => repository.findById(_idAccount))
        .thenAnswer((_) async => _marcoRossi);

    final Account account = await control.login(_email, _password);

    expect(account.email, _email);
    expect(account.statoOnboarding, StatoOnboarding.completato);
    verify(() => repository.accedi(_email, _password)).called(1);
    verifyNever(() => repository.esci());
  });

  // Preparazione: utente autenticato che preme "Esci" (OP2).
  // Esito atteso (TC_1.3_5): la sessione viene chiusa.
  test('tc_1_3_5_logout_chiude_la_sessione', () async {
    when(() => repository.esci()).thenAnswer((_) async {});

    await control.logout();

    verify(() => repository.esci()).called(1);
  });
}
