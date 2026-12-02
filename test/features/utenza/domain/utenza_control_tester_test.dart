// Test di unita' indipendenti (scritti dal tester, KCK-327) per
// RegistrazioneControl e AutenticazioneControl, con AccountRepository mockato
// (mocktail).
//
// Fonti degli esiti attesi, MAI il codice:
// - C12_TP §11.1.2 (Registrazione Giocatore, RF_ACC_2) e §11.1.3
//   (Autenticazione, RF_ACC_3): categorie, scelte e valori limite;
// - C12_TCS §1.1.2 e §1.1.3: input concreti e oracoli;
// - UC_ACC_1 (E1, E2, E3, passi 4-9);
// - DECISIONI_RAD D16 (messaggio generico del login, Player Card incompleta),
//   D20 (eta' obbligatoria, 14..120), D28 (password: almeno 8 caratteri, una
//   maiuscola e un numero; operazioni registra/salvaRuolo del repository).
//
// Regola della password: dal 2/12 (KCK-360) D28 e' allineata al Test Plan (FP),
// `^(?=.*[A-Z])(?=.*\d).{8,}$`: almeno 8 caratteri, una maiuscola e un numero.
// Il vecchio contrasto con "una lettera e un numero" non esiste piu': casi come
// "kickly2026" sono ora rifiutati (li prova validatore_password_test.dart).
//
// I nomi dei test non usano gli id tc_*: i test case di riferimento sono
// citati nei commenti.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/features/utenza/domain/account.dart';
import 'package:kickly/features/utenza/domain/account_repository.dart';
import 'package:kickly/features/utenza/domain/autenticazione_control.dart';
import 'package:kickly/features/utenza/domain/giocatore.dart';
import 'package:kickly/features/utenza/domain/registrazione_control.dart';
import 'package:kickly/features/utenza/domain/validatore_password.dart';
import 'package:mocktail/mocktail.dart';

class _MockAccountRepository extends Mock implements AccountRepository {}

// Dati validi della TCS (TC_1.2_11 / TC_1.3_4), tutti fittizi.
const _nome = 'Marco';
const _cognome = 'Rossi';
const _email = 'marco.rossi@gmail.com';
const _password = 'Kickly2026';
const _eta = 26;
const _idAccount = 'account-tester-1';

// Messaggio generico del login fallito deciso in D16.
const _messaggioCredenziali = 'Email o password non corretti';

/// Account appena registrato, senza ruolo (onboarding interrotto prima del
/// passo 7, UC_ACC_1 E3).
const _accountSenzaRuolo = Account(
  id: _idAccount,
  nome: _nome,
  cognome: _cognome,
  email: _email,
  eta: _eta,
  statoAccount: StatoAccount.attivo,
  statoOnboarding: StatoOnboarding.inCorso,
  preferenzeNotifiche: '{}',
);

/// Giocatore con ruolo confermato ma Player Card vuota (dopo salvaRuolo, D28).
const _giocatoreSenzaPlayerCard = Giocatore(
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

/// Giocatore con onboarding completato (pre-condizione di TC_1.3_x).
const _giocatoreCompleto = Giocatore(
  id: _idAccount,
  ruoloAccount: RuoloAccount.giocatore,
  nome: _nome,
  cognome: _cognome,
  email: _email,
  eta: _eta,
  statoAccount: StatoAccount.attivo,
  statoOnboarding: StatoOnboarding.completato,
  preferenzeNotifiche: '{}',
  ruoloPreferitoInCampo: 'Centrocampista',
  piedeDominante: 'Destro',
);

void main() {
  setUpAll(() {
    registerFallbackValue(_giocatoreSenzaPlayerCard);
  });

  group('RegistrazioneControl.registra (RF_ACC_2, UC_ACC_1 passi 3-4)', () {
    late _MockAccountRepository repository;
    late RegistrazioneControl control;

    setUp(() {
      repository = _MockAccountRepository();
      control = RegistrazioneControl(accountRepository: repository);
      // Nessun account esiste per l'email (scelta UE2 del TP), il servizio
      // di autenticazione crea l'account e ne restituisce l'id (D28).
      when(() => repository.findByEmail(any())).thenAnswer((_) async => null);
      when(() => repository.registra(any(), any(), any(), any(), any()))
          .thenAnswer((_) async => _idAccount);
    });

    /// Chiama registra con i dati validi della TCS, sostituendo solo il campo
    /// sotto test: cosi' ogni test isola una sola scelta del TP.
    Future<String> registraCon({
      Object? nome = _nome,
      Object? cognome = _cognome,
      Object? email = _email,
      Object? password = _password,
      Object? eta = _eta,
    }) {
      return control.registra(
        nome: nome as String?,
        cognome: cognome as String?,
        email: email as String?,
        password: password as String?,
        eta: eta as int?,
      );
    }

    /// Stato dopo un rifiuto: nessun account creato (UC_ACC_1 exit on
    /// failure), cioe' il repository non ha mai ricevuto registra().
    void verificaNessunAccountCreato() {
      verifyNever(() => repository.registra(any(), any(), any(), any(), any()));
      verifyNever(() => repository.salvaRuolo(any(), any()));
    }

    // ---------------- Nome (categoria LN, valori limite 0/1/30/31) --------

    // Preparazione: nome di 31 caratteri della TCS (TC_1.2_1), altri dati
    // validi. Atteso: errore sul nome (LN1, UC_ACC_1 E2), account non creato.
    test('nome di 31 caratteri: rifiutato, nessun account creato', () async {
      const nome = 'Mariaimmacolataaddoloratagiusep';
      expect(nome.length, 31);
      await expectLater(registraCon(nome: nome), throwsA(isA<AppException>()));
      verificaNessunAccountCreato();
    });

    // Preparazione: nome di esattamente 30 caratteri (limite superiore LN2).
    // Atteso: accettato, l'account viene creato con quel nome.
    test('nome di 30 caratteri: accettato e passato al repository', () async {
      const nome = 'Mariaimmacolataaddoloratagiuse';
      expect(nome.length, 30);
      final id = await registraCon(nome: nome);
      expect(id, _idAccount);
      verify(() => repository.registra(_email, _password, nome, _cognome, _eta))
          .called(1);
    });

    // Preparazione: nome di 1 carattere (limite inferiore LN2).
    // Atteso: accettato (0 < lunghezza <= 30).
    test('nome di 1 carattere: accettato', () async {
      expect(await registraCon(nome: 'M'), _idAccount);
      verify(() => repository.registra(_email, _password, 'M', _cognome, _eta))
          .called(1);
    });

    // Preparazione: nome vuoto e nome assente (lunghezza 0, LN1).
    // Atteso: errore, account non creato (campo mancante, UC_ACC_1 E2).
    test('nome vuoto o assente: rifiutato, nessun account creato', () async {
      await expectLater(registraCon(nome: ''), throwsA(isA<AppException>()));
      await expectLater(registraCon(nome: null), throwsA(isA<AppException>()));
      verificaNessunAccountCreato();
    });

    // ---------------- Cognome (categoria LC) ------------------------------

    // Preparazione: cognome vuoto come in TC_1.2_2, e assente.
    // Atteso: errore sul cognome (LC1, UC_ACC_1 E2), account non creato.
    test('cognome vuoto o assente: rifiutato, nessun account creato', () async {
      await expectLater(registraCon(cognome: ''), throwsA(isA<AppException>()));
      await expectLater(
        registraCon(cognome: null),
        throwsA(isA<AppException>()),
      );
      verificaNessunAccountCreato();
    });

    // Preparazione: cognome di 31 caratteri (limite LC1).
    // Atteso: errore, account non creato.
    test('cognome di 31 caratteri: rifiutato, nessun account creato', () async {
      const cognome = 'Rossibianchiverdinerigiallirosa';
      expect(cognome.length, 31);
      await expectLater(
        registraCon(cognome: cognome),
        throwsA(isA<AppException>()),
      );
      verificaNessunAccountCreato();
    });

    // Preparazione: cognome di 30 e di 1 carattere (limiti di LC2).
    // Atteso: entrambi accettati.
    test('cognome di 30 e di 1 carattere: accettati', () async {
      const cognome = 'Rossibianchiverdinerigialliros';
      expect(cognome.length, 30);
      expect(await registraCon(cognome: cognome), _idAccount);
      expect(await registraCon(cognome: 'R'), _idAccount);
      verify(() => repository.registra(_email, _password, _nome, cognome, _eta))
          .called(1);
      verify(() => repository.registra(_email, _password, _nome, 'R', _eta))
          .called(1);
    });

    // ---------------- Email (categoria FE, formato del TP) ----------------

    // Preparazione: email senza @ (TC_1.2_3), vuota e assente.
    // Atteso: errore sul campo email (FE1, UC_ACC_1 E2), account non creato.
    test('email senza @, vuota o assente: rifiutata', () async {
      for (final email in <String?>['marco.rossi.gmail.com', '', null]) {
        await expectLater(
          registraCon(email: email),
          throwsA(isA<AppException>()),
          reason: 'email "$email" non rispetta il formato del TP',
        );
      }
      verificaNessunAccountCreato();
    });

    // Preparazione: email al limite del formato del TP che NON lo rispettano:
    // senza dominio di primo livello, TLD di 1 carattere, TLD numerico,
    // parte locale vuota, spazio interno.
    // Atteso: errore con il codice dell'email non valida, account non creato.
    test('email al limite del formato e non valide: rifiutate', () async {
      const nonValide = [
        'marco.rossi@gmail',
        'marco.rossi@gmail.c',
        'marco.rossi@gmail.c0m',
        '@gmail.com',
        'marco rossi@gmail.com',
      ];
      for (final email in nonValide) {
        await expectLater(
          registraCon(email: email),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              AccountRepository.codiceEmailNonValida,
            ),
          ),
          reason: 'email "$email" non rispetta il formato del TP',
        );
      }
      verificaNessunAccountCreato();
    });

    // Preparazione: email al limite del formato del TP che lo rispettano:
    // TLD di 2 caratteri, parte locale di un carattere, caratteri ammessi
    // (+ % - _ .) e sottodominio.
    // Atteso: accettate (FE2), il repository riceve registra().
    test('email al limite del formato e valide: accettate', () async {
      const valide = [
        'm@g.it',
        'marco+kickly@gmail.com',
        'marco_rossi%1-a@mail.uni-sa.it',
      ];
      for (final email in valide) {
        expect(await registraCon(email: email), _idAccount, reason: email);
        verify(
          () => repository.registra(email, _password, _nome, _cognome, _eta),
        ).called(1);
      }
    });

    // Preparazione (TC_1.2_4): esiste gia' un account per l'email; il
    // repository lo segnala con il codice email_gia_registrata (D28).
    // Atteso: errore di email gia' registrata (UC_ACC_1 E1), nessun nuovo
    // account e nessun ruolo salvato.
    test('email gia registrata: errore email_gia_registrata', () async {
      when(() => repository.findByEmail(_email))
          .thenAnswer((_) async => _giocatoreCompleto);
      when(() => repository.registra(any(), any(), any(), any(), any()))
          .thenThrow(
            AppException(
              message: 'Email gia registrata',
              code: AccountRepository.codiceEmailGiaRegistrata,
            ),
          );
      await expectLater(
        registraCon(),
        throwsA(
          isA<AppException>().having(
            (e) => e.code,
            'code',
            AccountRepository.codiceEmailGiaRegistrata,
          ),
        ),
      );
      verifyNever(() => repository.salvaRuolo(any(), any()));
    });

    // ---------------- Password (categoria FP, D28) ------------------------

    // Preparazione: password errate con ENTRAMBE le regole (TP e D28):
    // 6 caratteri della TCS (TC_1.2_5), 7 caratteri (limite), solo lettere,
    // solo numeri, vuota.
    // Atteso: PasswordDeboleException con il messaggio di D28 (UC_ACC_1 E2),
    // account non creato.
    test('password debole: rifiutata con il messaggio di D28 (regola del Test Plan)', () async {
      // La password vuota e' un campo mancante (UC_ACC_1 E2), non debole: la
      // verifica il test della password assente.
      const deboli = ['Kick26', 'Kickly1', 'KickLyKick', '12345678'];
      for (final password in deboli) {
        await expectLater(
          registraCon(password: password),
          throwsA(
            isA<PasswordDeboleException>().having(
              (e) => e.message,
              'message',
              'La password deve avere almeno 8 caratteri, una maiuscola e un '
                  'numero',
            ),
          ),
          reason: 'password "$password"',
        );
      }
      verificaNessunAccountCreato();
    });

    // Preparazione: password assente (campo mancante).
    // Atteso: errore (FP1 "campo vuoto"), account non creato.
    test('password assente: rifiutata', () async {
      await expectLater(
        registraCon(password: null),
        throwsA(isA<AppException>()),
      );
      verificaNessunAccountCreato();
    });

    // Preparazione: password corrette con ENTRAMBE le regole: 8 caratteri
    // esatti (limite) e quella della TCS.
    // Atteso: accettate, la password passa solo al repository (D28).
    test('password valida per TP e D28, anche di 8 caratteri', () async {
      for (final password in ['Kickly12', _password]) {
        expect(await registraCon(password: password), _idAccount);
        verify(
          () => repository.registra(_email, password, _nome, _cognome, _eta),
        ).called(1);
      }
    });

    // ---------------- Eta' (categoria VE, D20) ----------------------------

    // Preparazione: eta' 13 (TC_1.2_6), 121, 0, negativa, assente.
    // Atteso: errore sull'eta' (VE1, D20, UC_ACC_1 E2), account non creato.
    test('eta fuori intervallo o assente: rifiutata', () async {
      for (final eta in <int?>[13, 121, 0, -1, null]) {
        await expectLater(
          registraCon(eta: eta),
          throwsA(isA<AppException>()),
          reason: 'eta $eta',
        );
      }
      verificaNessunAccountCreato();
    });

    // Preparazione: eta' 14 e 120 (limiti di VE2).
    // Atteso: accettate, l'account viene creato con quell'eta'.
    test('eta 14 e 120: accettate', () async {
      for (final eta in [14, 120]) {
        expect(await registraCon(eta: eta), _idAccount);
        verify(
          () => repository.registra(_email, _password, _nome, _cognome, eta),
        ).called(1);
      }
    });

    // Preparazione: tutti i dati validi della TCS.
    // Atteso: account creato una sola volta con esattamente quei dati e id
    // restituito (UC_ACC_1 passo 4); nessun ruolo ancora salvato (il ruolo
    // si sceglie al passo 6-7).
    test('dati validi: account creato con i dati inseriti', () async {
      expect(await registraCon(), _idAccount);
      verify(
        () => repository.registra(_email, _password, _nome, _cognome, _eta),
      ).called(1);
      verifyNever(() => repository.salvaRuolo(any(), any()));
    });
  });

  group('RegistrazioneControl onboarding (UC_ACC_1 passi 6-9, E3)', () {
    late _MockAccountRepository repository;
    late RegistrazioneControl control;

    setUp(() {
      repository = _MockAccountRepository();
      control = RegistrazioneControl(accountRepository: repository);
      when(() => repository.salvaRuolo(any(), any())).thenAnswer((_) async {});
      when(() => repository.findById(_idAccount))
          .thenAnswer((_) async => _giocatoreSenzaPlayerCard);
      when(() => repository.completaOnboardingGiocatore(any())).thenAnswer(
        (invocation) async => invocation.positionalArguments.first as Giocatore,
      );
    });

    // Preparazione: account appena creato; l'utente conferma "Giocatore".
    // Atteso: il ruolo Giocatore viene salvato come definitivo (passo 7, D28).
    test('conferma ruolo: salva il ruolo Giocatore', () async {
      await control.confermaRuolo(_idAccount);
      verify(() => repository.salvaRuolo(_idAccount, RuoloAccount.giocatore))
          .called(1);
    });

    // Preparazione (TC_1.2_8): ruolo confermato, Player Card con solo il
    // piede "Destro". Atteso: Player Card non salvata (D16), onboarding non
    // completato.
    test('player card senza ruolo in campo: non salvata', () async {
      for (final ruolo in <String?>[null, '']) {
        await expectLater(
          control.salvaPlayerCard(
            _idAccount,
            ruoloPreferitoInCampo: ruolo,
            piedeDominante: 'Destro',
          ),
          throwsA(isA<AppException>()),
        );
      }
      verifyNever(() => repository.completaOnboardingGiocatore(any()));
    });

    // Preparazione (TC_1.2_9): Player Card con solo "Centrocampista".
    // Atteso: Player Card non salvata (D16), onboarding non completato.
    test('player card senza piede dominante: non salvata', () async {
      for (final piede in <String?>[null, '']) {
        await expectLater(
          control.salvaPlayerCard(
            _idAccount,
            ruoloPreferitoInCampo: 'Centrocampista',
            piedeDominante: piede,
          ),
          throwsA(isA<AppException>()),
        );
      }
      verifyNever(() => repository.completaOnboardingGiocatore(any()));
    });

    // Preparazione (TC_1.2_11): Player Card con Centrocampista e Destro.
    // Atteso: Player Card salvata (passo 9) con esattamente quei valori,
    // per l'account indicato e con ruolo Giocatore.
    test('player card completa: salvata con ruolo e piede scelti', () async {
      final giocatore = await control.salvaPlayerCard(
        _idAccount,
        ruoloPreferitoInCampo: 'Centrocampista',
        piedeDominante: 'Destro',
      );
      final salvato =
          verify(() => repository.completaOnboardingGiocatore(captureAny()))
                  .captured
                  .single
              as Giocatore;
      expect(salvato.id, _idAccount);
      expect(salvato.ruoloAccount, RuoloAccount.giocatore);
      expect(salvato.ruoloPreferitoInCampo, 'Centrocampista');
      expect(salvato.piedeDominante, 'Destro');
      expect(giocatore.ruoloPreferitoInCampo, 'Centrocampista');
      expect(giocatore.piedeDominante, 'Destro');
    });

    // Preparazione (TC_1.2_7): account creato, ruolo mai confermato.
    // Atteso: al nuovo accesso si ripropone la scelta del ruolo (E3, D28).
    test('ripresa onboarding senza ruolo: scelta del ruolo', () async {
      expect(
        await control.passoOnboardingDaRiprendere(_accountSenzaRuolo),
        PassoOnboarding.sceltaRuolo,
      );
    });

    // Preparazione (TC_1.2_10): ruolo Giocatore registrato, Player Card non
    // salvata. Atteso: si ripropone la configurazione della Player Card.
    test('ripresa onboarding senza player card: player card', () async {
      expect(
        await control.passoOnboardingDaRiprendere(_giocatoreSenzaPlayerCard),
        PassoOnboarding.playerCard,
      );
    });

    // Preparazione: Giocatore con ruolo in campo ma senza piede dominante,
    // onboarding non completato. Atteso: Player Card (D28: "senza ruolo in
    // campo o piede dominante").
    test('ripresa onboarding con player card a meta: player card', () async {
      const aMeta = Giocatore(
        id: _idAccount,
        ruoloAccount: RuoloAccount.giocatore,
        nome: _nome,
        cognome: _cognome,
        email: _email,
        eta: _eta,
        statoAccount: StatoAccount.attivo,
        statoOnboarding: StatoOnboarding.inCorso,
        preferenzeNotifiche: '{}',
        ruoloPreferitoInCampo: 'Centrocampista',
      );
      expect(
        await control.passoOnboardingDaRiprendere(aMeta),
        PassoOnboarding.playerCard,
      );
    });

    // Preparazione (TC_1.2_11 / TC_1.3_4): onboarding completato.
    // Atteso: nessun passo da riproporre, si va alla dashboard.
    test('ripresa onboarding completato: nessun passo', () async {
      expect(
        await control.passoOnboardingDaRiprendere(_giocatoreCompleto),
        PassoOnboarding.nessuno,
      );
    });

    // Preparazione: sessione aperta per un account senza ruolo, metodo
    // chiamato senza argomenti. Atteso: scelta del ruolo (E3, al successivo
    // accesso il sistema ripropone il passo interrotto).
    test('ripresa onboarding della sessione aperta: scelta ruolo', () async {
      when(() => repository.idAccountAutenticato()).thenReturn(_idAccount);
      when(() => repository.findById(_idAccount))
          .thenAnswer((_) async => _accountSenzaRuolo);
      expect(
        await control.passoOnboardingDaRiprendere(),
        PassoOnboarding.sceltaRuolo,
      );
    });
  });

  group('AutenticazioneControl (RF_ACC_3)', () {
    late _MockAccountRepository repository;
    late AutenticazioneControl control;
    // Id della sessione aperta, simulata dal mock del repository.
    String? sessione;

    setUp(() {
      sessione = null;
      repository = _MockAccountRepository();
      control = AutenticazioneControl(accountRepository: repository);
      when(() => repository.idAccountAutenticato()).thenAnswer((_) => sessione);
      when(() => repository.esci()).thenAnswer((_) async {
        sessione = null;
      });
      // Pre-condizione TCS 1.1.3: esiste solo marco.rossi@gmail.com con
      // password Kickly2026; ogni altra combinazione e' rifiutata dal servizio.
      when(() => repository.accedi(any(), any())).thenAnswer((inv) async {
        final email = inv.positionalArguments[0] as String;
        final password = inv.positionalArguments[1] as String;
        if (email == _email && password == _password) {
          sessione = _idAccount;
          return _idAccount;
        }
        throw AppException(
          message: 'Credenziali rifiutate',
          code: AccountRepository.codiceCredenzialiNonValide,
        );
      });
      when(() => repository.findByEmail(any())).thenAnswer(
        (inv) async =>
            inv.positionalArguments.first == _email ? _giocatoreCompleto : null,
      );
      when(() => repository.findById(_idAccount))
          .thenAnswer((_) async => _giocatoreCompleto);
    });

    // Preparazione (TC_1.3_1): email "marco.rossi@gmail" senza TLD.
    // Atteso: errore di formato email (FE1), nessun accesso al servizio,
    // utente non autenticato.
    test(
      'login con email senza TLD: errore formato, non autenticato',
      () async {
        await expectLater(
          control.login('marco.rossi@gmail', _password),
          throwsA(
            isA<AppException>().having(
              (e) => e.code,
              'code',
              AccountRepository.codiceEmailNonValida,
            ),
          ),
        );
        verifyNever(() => repository.accedi(any(), any()));
        expect(control.autenticato, isFalse);
      },
    );

    // Preparazione: email vuota o password vuota (D16: errore sul campo).
    // Atteso: CampoObbligatorioException sul campo giusto, nessun accesso.
    test('login con campo vuoto: errore sul campo, non autenticato', () async {
      await expectLater(
        control.login('', _password),
        throwsA(
          isA<CampoObbligatorioException>().having(
            (e) => e.campo,
            'campo',
            CampoObbligatorioException.email,
          ),
        ),
      );
      await expectLater(
        control.login(_email, ''),
        throwsA(
          isA<CampoObbligatorioException>().having(
            (e) => e.campo,
            'campo',
            CampoObbligatorioException.password,
          ),
        ),
      );
      verifyNever(() => repository.accedi(any(), any()));
      expect(control.autenticato, isFalse);
    });

    // Preparazione (TC_1.3_2): email ben formata ma non registrata.
    // Atteso: messaggio generico D16 "Email o password non corretti",
    // utente non autenticato.
    test('login con email non registrata: messaggio generico', () async {
      await expectLater(
        control.login('giulia.bianchi@gmail.com', _password),
        throwsA(
          isA<CredenzialiNonCorretteException>().having(
            (e) => e.message,
            'message',
            _messaggioCredenziali,
          ),
        ),
      );
      expect(control.autenticato, isFalse);
    });

    // Preparazione (TC_1.3_3): email registrata, password Kickly2025.
    // Atteso: stesso messaggio generico del caso precedente (D16: non si
    // rivela quale dato e' errato), utente non autenticato.
    test('login con password errata: stesso messaggio generico', () async {
      Object? erroreEmail;
      Object? errorePassword;
      try {
        await control.login('giulia.bianchi@gmail.com', _password);
      } on Object catch (e) {
        erroreEmail = e;
      }
      try {
        await control.login(_email, 'Kickly2025');
      } on Object catch (e) {
        errorePassword = e;
      }
      expect(errorePassword, isA<CredenzialiNonCorretteException>());
      expect((errorePassword! as AppException).message, _messaggioCredenziali);
      expect(
        (errorePassword as AppException).message,
        (erroreEmail! as AppException).message,
      );
      expect(control.autenticato, isFalse);
    });

    // Preparazione (TC_1.3_4): credenziali corrette, onboarding completato.
    // Atteso: utente autenticato e Account del Giocatore restituito (la GUI
    // mostra la dashboard).
    test('login corretto: autenticato e account restituito', () async {
      final account = await control.login(_email, _password);
      expect(account.id, _idAccount);
      expect(account.email, _email);
      expect(account.ruoloAccount, RuoloAccount.giocatore);
      verify(() => repository.accedi(_email, _password)).called(1);
      expect(control.autenticato, isTrue);
      expect(control.idAccountAutenticato, _idAccount);
    });

    // Preparazione (TC_1.3_5): utente autenticato come Giocatore.
    // Atteso: la sessione viene chiusa; dopo il logout l'utente non e' piu'
    // autenticato e deve rifare l'accesso.
    test('logout: sessione chiusa, utente non autenticato', () async {
      await control.login(_email, _password);
      expect(control.autenticato, isTrue);
      await control.logout();
      verify(() => repository.esci()).called(1);
      expect(control.autenticato, isFalse);
      expect(control.idAccountAutenticato, isNull);
    });
  });
}
