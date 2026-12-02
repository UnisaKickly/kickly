// Test della regola della password (KCK-360, D28 allineata al Test Plan).
//
// Perche': D28 chiedeva "una lettera e un numero", il Test Plan (C12_TP §11.1,
// categoria FP) e la TCS (TC_1.2_5) chiedono "una maiuscola e un numero". Vale
// il Test Plan: formato `^(?=.*[A-Z])(?=.*\d).{8,}$`. Gli esiti attesi vengono
// dal Test Plan e dalla TCS, non dal comportamento del codice.
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/utenza/domain/validatore_password.dart';

void main() {
  group('password valide (rispettano il formato del Test Plan)', () {
    // Esempi della TCS (TC_1.2_*) e un caso al limite di lunghezza.
    for (final password in [
      'Kickly2026',
      'PasswordFittizia1!',
      'Abcdefg1',
      'calcettO9',
    ]) {
      test('"$password" e\' accettata', () {
        expect(() => validaPassword(password), returnsNormally);
      });
    }
  });

  group('password deboli (non rispettano il formato)', () {
    // Ogni caso viola una sola condizione: lunghezza, maiuscola o numero.
    const casi = {
      'Kick26': 'solo 6 caratteri (TC_1.2_5)',
      'Abcdef1': '7 caratteri, uno meno del minimo',
      'kickly2026': 'nessuna maiuscola: valida per D28, non per il Test Plan',
      'calcetto': 'nessuna maiuscola e nessun numero (TC_1.2_5)',
      'KicklyKick': 'nessun numero',
      '12345678': 'nessuna maiuscola',
      '': 'vuota',
    };
    casi.forEach((password, motivo) {
      test('"$password" e\' rifiutata: $motivo', () {
        expect(
          () => validaPassword(password),
          throwsA(
            isA<PasswordDeboleException>().having(
              (errore) => errore.code,
              'code',
              'password_debole',
            ),
          ),
        );
      });
    });
  });

  test('il messaggio dice maiuscola e numero, non solo una lettera', () {
    expect(
      PasswordDeboleException().message,
      'La password deve avere almeno 8 caratteri, una maiuscola e un numero',
    );
  });
}
