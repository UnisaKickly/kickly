import '../../../core/errors/app_exception.dart';
import 'account_repository.dart';

/// Formato dell'email del Test Plan (C12_TP §11.1, categoria FE).
///
/// E' lo stesso per registrazione (RF_ACC_1, RF_ACC_2) e login (RF_ACC_3):
/// sta in un solo punto, come la regola della password (D28).
final RegExp _formatoEmail = RegExp(
  r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
);

/// Controlla il formato dell'email prima di chiamare il servizio di
/// autenticazione (KCK-327, TC_1.2_3 e TC_1.3_1).
///
/// Lancia un'AppException con codice [AccountRepository.codiceEmailNonValida],
/// lo stesso che il repository usa quando il servizio rifiuta l'indirizzo:
/// cosi' le Boundary riconoscono l'errore di formato dal codice (FormLogin lo
/// mostra sul campo Email).
void validaEmail(String email) {
  if (!_formatoEmail.hasMatch(email)) {
    throw AppException(
      message: 'Inserisci un indirizzo email valido',
      code: AccountRepository.codiceEmailNonValida,
    );
  }
}
