// Test della GUI DettaglioPartita (UI_PAR_4) sullo stato della quota del
// Giocatore: KCK-369 (TC_5.1_2) e KCK-370 (TC_5.1_3). L'esito atteso viene da
// UC_PAG_1 e dalla TCS (C12_TCS.md, sez. 1.5.1), non dal codice.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:kickly/core/provider/gestione_lega_provider.dart';
import 'package:kickly/core/provider/gestione_partecipazione_provider.dart';
import 'package:kickly/core/provider/gestione_partita_provider.dart';
import 'package:kickly/core/provider/gestione_transazioni_provider.dart';
import 'package:kickly/features/pagamenti/domain/gestione_transazioni_control.dart';
import 'package:kickly/features/pagamenti/domain/quota.dart';
import 'package:kickly/features/partite/domain/gestione_partecipazione_control.dart';
import 'package:kickly/features/partite/domain/gestione_partita_control.dart';
import 'package:kickly/features/partite/domain/partita.dart';
import 'package:kickly/features/partite/presentation/dettaglio_partita.dart';
import 'package:kickly/features/strutture/domain/campo.dart';
import 'package:mocktail/mocktail.dart';

class _MockGestionePartitaControl extends Mock
    implements GestionePartitaControl {}

class _MockGestionePartecipazioneControl extends Mock
    implements GestionePartecipazioneControl {}

class _MockGestioneTransazioniControl extends Mock
    implements GestioneTransazioniControl {}

void main() {
  const idGiocatore = 'giocatore-1';
  const campo = Campo(
    id: 'campo-1',
    gestoreCampoId: 'gestore-1',
    nome: 'Centro Sportivo Arechi, Campo 2',
    ubicazione: 'Salerno',
    tariffaOraria: 60,
    orariDisponibilita: '{}',
  );

  late _MockGestionePartitaControl partitaControl;
  late _MockGestionePartecipazioneControl partecipazioneControl;
  late _MockGestioneTransazioniControl transazioniControl;

  setUp(() {
    partitaControl = _MockGestionePartitaControl();
    partecipazioneControl = _MockGestionePartecipazioneControl();
    transazioniControl = _MockGestioneTransazioniControl();
    when(() => partecipazioneControl.osservaPostiDisponibili(any()))
        .thenAnswer((_) => Stream<int>.value(0));
  });

  // Mostra DettaglioPartita per una partita Completa (10 su 10) con la quota
  // e il termine indicati.
  Future<void> mostra(
    WidgetTester tester, {
    required String statoVersamento,
    required Duration terminePerRispettoAdOra,
  }) async {
    // Schermo alto: la ListView costruisce solo i figli visibili.
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final partita = Partita(
      id: 'partita-1',
      giocatoreId: 'altro-giocatore',
      dataOra: DateTime.now().add(const Duration(days: 2)),
      tipologia: TipologiaPartita.cinqueVsCinque,
      privacy: PrivacyPartita.pubblica,
      numPartecipantiRichiesti: 10,
      stato: StatoPartita.completa,
    );
    when(
      () => transazioniControl.leggiQuotaGiocatore(
        partitaId: any(named: 'partitaId'),
        idGiocatore: any(named: 'idGiocatore'),
      ),
    ).thenAnswer(
      (_) async => Quota(
        id: 'quota-1',
        partecipazioneId: 'partecipazione-1',
        importo: 6,
        statoVersamento: statoVersamento,
        termineVersamento: DateTime.now().add(terminePerRispettoAdOra),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gestionePartitaControlProvider.overrideWithValue(partitaControl),
          gestionePartecipazioneControlProvider.overrideWithValue(
            partecipazioneControl,
          ),
          gestioneTransazioniControlProvider.overrideWithValue(
            transazioniControl,
          ),
          idGiocatoreAutenticatoProvider.overrideWithValue(() => idGiocatore),
        ],
        child: MaterialApp(
          home: DettaglioPartita.rsvp(
            partita: partita,
            campo: campo,
            tariffaOraria: 60,
            quotaIndividuale: 6,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // TC_5.1_2: quota già versata. Il comando di pagamento non è disponibile e
  // compare "Quota già versata".
  testWidgets('tc_5_1_2_dettaglio_partita_mostra_quota_gia_versata', (
    tester,
  ) async {
    await mostra(
      tester,
      statoVersamento: StatoVersamento.versata,
      terminePerRispettoAdOra: const Duration(hours: 5),
    );

    expect(find.text('Quota già versata'), findsOneWidget);
    expect(find.text('Paga la quota'), findsNothing);
  });

  // TC_5.1_7: tornando dal pagamento il dettaglio rilegge la quota dal Control.
  testWidgets('tc_5_1_7_dettaglio_aggiorna_quota_al_ritorno_dal_pagamento', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final partita = Partita(
      id: 'partita-1',
      giocatoreId: 'altro-giocatore',
      dataOra: DateTime.now().add(const Duration(days: 2)),
      tipologia: TipologiaPartita.cinqueVsCinque,
      privacy: PrivacyPartita.pubblica,
      numPartecipantiRichiesti: 10,
      stato: StatoPartita.completa,
    );
    String statoVersamento = StatoVersamento.daVersare;
    int lettureQuota = 0;
    when(
      () => transazioniControl.leggiQuotaGiocatore(
        partitaId: any(named: 'partitaId'),
        idGiocatore: any(named: 'idGiocatore'),
      ),
    ).thenAnswer((_) async {
      lettureQuota++;
      return Quota(
        id: 'quota-1',
        partecipazioneId: 'partecipazione-1',
        importo: 6,
        statoVersamento: statoVersamento,
        termineVersamento: DateTime.now().add(const Duration(hours: 5)),
      );
    });

    final router = GoRouter(
      initialLocation: '/partite/partita-1',
      routes: [
        GoRoute(
          path: '/partite/:partitaId',
          builder: (context, state) => DettaglioPartita.rsvp(
            partita: partita,
            campo: campo,
            tariffaOraria: 60,
            quotaIndividuale: 6,
          ),
        ),
        GoRoute(
          path: '/pagamento/:quotaId/:partitaId',
          builder: (context, state) => Scaffold(
            body: Center(
              child: FilledButton(
                key: const Key('test_conferma_pagamento'),
                onPressed: () {
                  statoVersamento = StatoVersamento.versata;
                  context.pop();
                },
                child: const Text('Conferma pagamento simulata'),
              ),
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gestionePartitaControlProvider.overrideWithValue(partitaControl),
          gestionePartecipazioneControlProvider.overrideWithValue(
            partecipazioneControl,
          ),
          gestioneTransazioniControlProvider.overrideWithValue(
            transazioniControl,
          ),
          idGiocatoreAutenticatoProvider.overrideWithValue(() => idGiocatore),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Paga la quota'), findsOneWidget);
    await tester.tap(find.text('Paga la quota'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('test_conferma_pagamento')));
    await tester.pumpAndSettle();

    expect(lettureQuota, greaterThan(1));
    expect(find.text('Quota già versata'), findsOneWidget);
    expect(find.text('Paga la quota'), findsNothing);
  });

  // TC_5.1_3: termine di versamento scaduto con la partita ancora Completa. Il
  // comando di pagamento non è disponibile e il sistema segnala la scadenza e
  // che la partita viene annullata.
  testWidgets('tc_5_1_3_dettaglio_partita_segnala_termine_scaduto', (
    tester,
  ) async {
    await mostra(
      tester,
      statoVersamento: StatoVersamento.daVersare,
      terminePerRispettoAdOra: const Duration(minutes: -90),
    );

    expect(find.text('Paga la quota'), findsNothing);
    final scadenza = find.byKey(const Key('dettaglio_partita_termine_scaduto'));
    expect(scadenza, findsOneWidget);
    expect(
      (tester.widget<Text>(scadenza).data ?? ''),
      allOf(contains('termine'), contains('scaduto'), contains('annullata')),
    );
  });
}
