import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/partite/data/supabase_partecipazione_repository.dart';

void main() {
  // TC_3.2_4: una lettura precedente non deve ripristinare il conteggio 9/10
  // dopo la risposta RSVP che ha completato la partita.
  test('tc_3_2_4_refresh_obsoleto_non_sovrascrive_esito_rsvp', () async {
    final sequenziatore = SequenziatoreRefreshPartecipazioni();
    final letturaPrecedente = Completer<int>();
    final richiestaPrecedente = sequenziatore.inizia();
    final risultatoPrecedente = letturaPrecedente.future.then(
      (int posti) =>
          sequenziatore.eCorrente(richiestaPrecedente) ? posti : null,
    );
    final letturaSuccessiva = Completer<int>();
    final richiestaSuccessiva = sequenziatore.inizia();
    final risultatoSuccessivo = letturaSuccessiva.future.then(
      (int posti) =>
          sequenziatore.eCorrente(richiestaSuccessiva) ? posti : null,
    );

    letturaSuccessiva.complete(0);
    expect(await risultatoSuccessivo, 0);
    letturaPrecedente.complete(1);
    expect(await risultatoPrecedente, isNull);

    final letturaPrimaRsvp = Completer<int>();
    final richiestaPrimaRsvp = sequenziatore.inizia();
    final risultatoPrimaRsvp = letturaPrimaRsvp.future.then(
      (int posti) => sequenziatore.eCorrente(richiestaPrimaRsvp) ? posti : null,
    );
    sequenziatore.invalida();
    letturaPrimaRsvp.complete(1);
    expect(await risultatoPrimaRsvp, isNull);
  });
}
