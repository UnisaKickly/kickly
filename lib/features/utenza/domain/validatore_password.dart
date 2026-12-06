import '../../../core/errors/app_exception.dart';

/// Formato della password del Test Plan (C12_TP §11.1, categoria FP): almeno 8
/// caratteri, una maiuscola e un numero.
///
/// E' la stessa espressione del Test Plan, copiata senza modifiche: i test
/// case della TCS (TC_1.2_5 e altri) nascono da questo formato. Allinea D28,
/// che prima chiedeva solo "una lettera" (KCK-360).
final RegExp _formatoPassword = RegExp(r'^(?=.*[A-Z])(?=.*\d).{8,}$');

/// Errore mostrato quando una password non rispetta i requisiti minimi (D28,
/// allineata al Test Plan).
class PasswordDeboleException extends AppException {
  /// Crea l'errore con il messaggio previsto per la registrazione e il reset.
  PasswordDeboleException()
    : super(
        message:
            'La password deve avere almeno 8 caratteri, una maiuscola e un '
            'numero',
        code: 'password_debole',
      );
}

/// Valida i requisiti minimi della password condivisi da registrazione e reset.
///
/// Lancia [PasswordDeboleException] se manca la lunghezza, una maiuscola o un
/// numero, così i Control di registrazione e recupero applicano la stessa
/// regola di dominio.
void validaPassword(String password) {
  if (!_formatoPassword.hasMatch(password)) {
    throw PasswordDeboleException();
  }
}
