import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/core/provider/gestione_lega_provider.dart';
import 'package:kickly/core/provider/voto_mvp_provider.dart';
import 'package:kickly/features/partite/domain/partecipazione.dart';
import 'package:kickly/features/voto_notifiche/domain/voto_mvp_control.dart';
import 'package:kickly/features/voto_notifiche/presentation/form_voto_mvp.dart';
import 'package:mocktail/mocktail.dart';

/// Mocktail del Control, senza repository o servizi reali.
class _VotoMVPControlFinto extends Mock implements VotoMVPControl {}

/// Costruisce la schermata con Control e identità autenticata sostituibili.
Widget _appVotoMVP({
  required VotoMVPControl control,
  String? votanteId = 'giocatore-1',
}) {
  return ProviderScope(
    overrides: [
      votoMVPControlProvider.overrideWithValue(control),
      idGiocatoreAutenticatoProvider.overrideWithValue(() => votanteId),
    ],
    child: const MaterialApp(home: FormVotoMVP(partitaId: 'partita-1')),
  );
}

/// Crea una partecipazione fittizia con statistiche visibili nella GUI.
Partecipazione _partecipazione({
  required String id,
  required String giocatoreId,
  int gol = 1,
  int assist = 0,
}) {
  return Partecipazione(
    id: id,
    giocatoreId: giocatoreId,
    partitaId: 'partita-1',
    rispostaStato: RispostaStato.confermata,
    dataRisposta: DateTime.utc(2026, 12, 1, 19),
    golPartita: gol,
    assistPartita: assist,
  );
}

/// Esegue i pump necessari a completare il caricamento asincrono iniziale.
Future<void> _completaCaricamento(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Apre la selezione dopo il caricamento dei partecipanti.
Future<void> _apriSelezione(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('form_voto_mvp_apri')));
  await tester.pump();
}

/// Verifica gli stati e i messaggi Boundary di UC_MVP_1 (RF_POS_1).
void main() {
  const String partitaId = 'partita-1';
  const String votanteId = 'giocatore-1';
  const String votatoId = 'giocatore-2';
  const String terzoGiocatoreId = 'giocatore-3';

  late _VotoMVPControlFinto control;
  final List<Partecipazione> giocatori = [
    _partecipazione(id: 'partecipazione-2', giocatoreId: votatoId, gol: 3),
    _partecipazione(
      id: 'partecipazione-3',
      giocatoreId: terzoGiocatoreId,
      assist: 2,
    ),
  ];

  setUp(() {
    control = _VotoMVPControlFinto();
  });

  testWidgets('tc_4_1_1_caricamento_e_errore_rete', (
    WidgetTester tester,
  ) async {
    // TC 4.1.1: mostra il caricamento e poi il messaggio di rete.
    final Completer<List<Partecipazione>> caricamento =
        Completer<List<Partecipazione>>();
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) => caricamento.future);

    await tester.pumpWidget(_appVotoMVP(control: control));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    caricamento.completeError(AppException.network());
    await _completaCaricamento(tester);

    expect(find.text(AppException.network().message), findsOneWidget);
    expect(find.text('Vota l\'MVP'), findsNothing);
  });

  testWidgets('tc_4_1_2_partita_non_conclusa_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.2: il messaggio del Control informa che la partita non è conclusa.
    final AppException errore = AppException(
      message: 'La partita non e\' conclusa',
      code: 'partita_non_conclusa',
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_3_votante_non_partecipante_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.3: il Control impedisce il voto a chi non ha partecipato.
    final AppException errore = AppException(
      message: 'Il giocatore non ha partecipato alla partita',
      code: 'giocatore_non_partecipante',
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_4_votazione_chiusa_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.4: il messaggio del Control informa che la finestra è chiusa.
    final AppException errore = AppException(
      message: 'La votazione MVP e\' chiusa',
      code: 'votazione_chiusa',
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_5_voto_gia_espresso_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.5: un secondo tentativo mostra l'errore del Control.
    final AppException errore = AppException(
      message: 'Hai gia\' espresso il voto per questa partita',
      code: 'voto_gia_espresso',
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => giocatori);
    when(() => control.votaMVP(partitaId, votanteId, votatoId))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);
    await _apriSelezione(tester);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('form_voto_mvp_giocatore_partecipazione-2'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('form_voto_mvp_conferma')),
    );
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_6_voto_senza_selezione_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.6: il Control rifiuta la conferma senza una selezione.
    final AppException errore = AppException(
      message: 'Seleziona un giocatore da votare',
      code: 'giocatore_non_selezionato',
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => giocatori);
    when(() => control.votaMVP(partitaId, votanteId, null))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);
    await _apriSelezione(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('form_voto_mvp_conferma')),
    );
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_7_autovoto_rifiutato_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.7: simula l'errore del Control per verificare il messaggio Boundary.
    final AppException errore = AppException(
      message: 'Non e\' possibile votare se stessi',
      code: 'autovoto_non_ammesso',
    );
    final Partecipazione partecipazioneVotante = _partecipazione(
      id: 'partecipazione-1',
      giocatoreId: votanteId,
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => [partecipazioneVotante]);
    when(() => control.votaMVP(partitaId, votanteId, votanteId))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);
    await _apriSelezione(tester);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('form_voto_mvp_giocatore_partecipazione-1'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('form_voto_mvp_conferma')),
    );
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_8_votato_non_partecipante_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.8: il messaggio del Control resta visibile se il votato non è valido.
    final AppException errore = AppException(
      message: 'Il giocatore non ha partecipato alla partita',
      code: 'giocatore_non_partecipante',
    );
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => giocatori);
    when(() => control.votaMVP(partitaId, votanteId, votatoId))
        .thenAnswer((_) async => throw errore);

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);
    await _apriSelezione(tester);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('form_voto_mvp_giocatore_partecipazione-2'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('form_voto_mvp_conferma')),
    );
    await _completaCaricamento(tester);

    expect(find.text(errore.message), findsOneWidget);
  });

  testWidgets('tc_4_1_9_errore_rete_alla_conferma_mostra_errore', (
    WidgetTester tester,
  ) async {
    // TC 4.1.9: l'errore di rete non presenta la conferma come riuscita.
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => giocatori);
    when(() => control.votaMVP(partitaId, votanteId, votatoId))
        .thenAnswer((_) async => throw AppException.network());

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);
    await _apriSelezione(tester);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('form_voto_mvp_giocatore_partecipazione-2'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('form_voto_mvp_conferma')),
    );
    await _completaCaricamento(tester);

    expect(find.text(AppException.network().message), findsOneWidget);
    expect(find.text('Voto registrato'), findsNothing);
  });

  testWidgets('tc_4_1_10_voto_registrato_mostra_conferma', (
    WidgetTester tester,
  ) async {
    // TC 4.1.10: dopo il salvataggio appare la schermata di successo.
    when(() => control.caricaGiocatoriVotabili(partitaId, votanteId))
        .thenAnswer((_) async => giocatori);
    when(() => control.votaMVP(partitaId, votanteId, votatoId))
        .thenAnswer((_) async {});

    await tester.pumpWidget(_appVotoMVP(control: control));
    await _completaCaricamento(tester);
    await _apriSelezione(tester);
    await tester.tap(
      find.byKey(
        const ValueKey<String>('form_voto_mvp_giocatore_partecipazione-2'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('form_voto_mvp_conferma')),
    );
    await _completaCaricamento(tester);

    expect(find.text('Voto registrato'), findsWidgets);
    expect(
      find.text(
        'La tua preferenza è stata salvata. Il risultato sarà pubblicato '
        'alla chiusura della votazione.',
      ),
      findsOneWidget,
    );
    verify(() => control.votaMVP(partitaId, votanteId, votatoId)).called(1);
  });
}
