// Widget test di FormAdesioneLega (KCK-312, RF_LEG_2, UI_LEG_4 e UI_LEG_5):
// caricamento, errore di rete, esito positivo con codice e con link, un
// messaggio per ogni eccezione di GestioneAdesioneControl e il limite di 3
// interazioni di RNF_U_2. Gli esiti attesi vengono da UC_LEG_1 (passo 7, E2)
// e da DECISIONI_RAD D17. I test case TC_2.2_* sono di sistema (Patrol,
// KCK-332): qui il Control e' finto (mocktail), nessun accesso al DB.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/core/provider/gestione_lega_provider.dart';
import 'package:kickly/core/router/app_router.dart';
import 'package:kickly/features/leghe/domain/gestione_adesione_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';
import 'package:mocktail/mocktail.dart';

import 'control_finto.dart';

/// GestioneAdesioneControl finto: ogni test decide risposta o eccezione.
class _GestioneAdesioneControlFinto extends Mock
    implements GestioneAdesioneControl {}

const Lega _amiciDelCalcetto = Lega(
  id: '00000000-0000-4000-8000-000000000401',
  nome: 'Amici del Calcetto',
  tipologiaMatch: TipologiaMatch.cinqueVsCinque,
  privacy: PrivacyLega.privata,
  codiceInvito: 'KCK2A2B2',
);

const String _linkValido =
    'https://unisakickly.github.io/kickly/#/lega/invito/KCK2A2B2';

/// Avvia l'app autenticata sulla rotta [percorso] con i Control finti.
Future<void> _apri(
  WidgetTester tester,
  GestioneAdesioneControl adesione,
  String percorso, {
  GestioneLegaControlFinto? leghe,
}) async {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  final AppRouter appRouter = AppRouter(
    sessioneProvider: SessioneAutenticataFinta(),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        gestioneAdesioneControlProvider.overrideWithValue(adesione),
        gestioneLegaControlProvider.overrideWithValue(
          leghe ?? GestioneLegaControlFinto(),
        ),
        idGiocatoreAutenticatoProvider.overrideWithValue(
          () => idGiocatoreFinto,
        ),
      ],
      child: MaterialApp.router(routerConfig: appRouter.router),
    ),
  );
  appRouter.router.go(percorso);
  await tester.pumpAndSettle();
}

/// Scrive [codice] nel campo e preme "Conferma e unisciti".
Future<void> _conferma(WidgetTester tester, String codice) async {
  await tester.enterText(
    find.byKey(const Key('form_adesione_lega_codice')),
    codice,
  );
  await tester.pump();
  await tester.tap(find.byKey(const Key('form_adesione_lega_conferma')));
  await tester.pumpAndSettle();
}

void main() {
  late _GestioneAdesioneControlFinto control;

  setUp(() => control = _GestioneAdesioneControlFinto());

  /// Fa lanciare [errore] a uniscitiConCodice.
  void codiceLancia(Object errore) => when(
    () => control.uniscitiConCodice(
      codiceInvito: any(named: 'codiceInvito'),
      idGiocatore: any(named: 'idGiocatore'),
    ),
  ).thenThrow(errore);

  // Preparazione: codice valido di una lega di cui il Giocatore non e' membro.
  // Esito atteso (UC_LEG_1 passo 7): il Control riceve codice e Giocatore,
  // si apre la lega con il messaggio di conferma.
  testWidgets('codice valido: unisce il giocatore e apre la lega', (
    tester,
  ) async {
    when(
      () => control.uniscitiConCodice(
        codiceInvito: 'KCK2A2B2',
        idGiocatore: idGiocatoreFinto,
      ),
    ).thenAnswer((_) async => _amiciDelCalcetto);
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK2A2B2');

    verify(
      () => control.uniscitiConCodice(
        codiceInvito: 'KCK2A2B2',
        idGiocatore: idGiocatoreFinto,
      ),
    ).called(1);
    expect(find.text('Amici del Calcetto'), findsOneWidget);
    expect(
      find.text('Ti sei unito alla lega «Amici del Calcetto»'),
      findsOneWidget,
    );
  });

  // Preparazione: il Control non ha ancora risposto.
  // Esito atteso: indicatore di caricamento e pulsante disattivato (niente
  // doppio invio).
  testWidgets('durante la richiesta mostra il caricamento', (tester) async {
    final Completer<Lega> risposta = Completer<Lega>();
    when(
      () => control.uniscitiConCodice(
        codiceInvito: any(named: 'codiceInvito'),
        idGiocatore: any(named: 'idGiocatore'),
      ),
    ).thenAnswer((_) => risposta.future);
    await _apri(tester, control, '/leghe/unisciti');

    await tester.enterText(
      find.byKey(const Key('form_adesione_lega_codice')),
      'KCK2A2B2',
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('form_adesione_lega_conferma')));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('form_adesione_lega_conferma')),
          )
          .onPressed,
      isNull,
    );

    risposta.complete(_amiciDelCalcetto);
    await tester.pumpAndSettle();
  });

  // Preparazione: campo vuoto.
  // Esito atteso: non c'e' nulla da inviare, il pulsante e' disattivato.
  testWidgets('senza codice il pulsante e\' disattivato', (tester) async {
    await _apri(tester, control, '/leghe/unisciti');

    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const Key('form_adesione_lega_conferma')),
          )
          .onPressed,
      isNull,
    );
  });

  // Preparazione: rete assente.
  // Esito atteso: messaggio di rete, si resta sul modulo con il codice per
  // riprovare.
  testWidgets('errore di rete: messaggio e codice conservato', (tester) async {
    codiceLancia(AppException.network());
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK2A2B2');

    expect(
      tester
          .widget<Text>(find.byKey(const Key('form_adesione_lega_errore')))
          .data,
      AppException.network().message,
    );
    expect(find.text('KCK2A2B2'), findsOneWidget);
    expect(find.text('Conferma e unisciti'), findsOneWidget);
  });

  // Preparazione: codice inesistente o con formato non valido.
  // Esito atteso (UC_LEG_1 E2, UI_LEG_5): "Codice non valido", nessuna
  // iscrizione, "Riprova inserimento" torna al campo.
  testWidgets('codice non valido mostra UI_LEG_5 e permette di riprovare', (
    tester,
  ) async {
    codiceLancia(CodiceInvitoNonValidoException());
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK9Z9Z9');

    expect(find.text('Codice non valido'), findsOneWidget);
    expect(
      tester
          .widget<Text>(
            find.byKey(const Key('form_adesione_lega_descrizione_errore')),
          )
          .data,
      'Il codice «KCK9Z9Z9» non è valido o non corrisponde a nessuna '
      'lega attiva. '
      'Nessuna iscrizione è stata registrata.',
    );

    await tester.tap(find.byKey(const Key('form_adesione_lega_riprova')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('form_adesione_lega_codice')), findsOneWidget);
    expect(find.text('KCK9Z9Z9'), findsOneWidget);
  });

  // Preparazione: codice esistente ma scaduto.
  // Esito atteso (UC_LEG_1 E2): "Codice scaduto", nessuna iscrizione.
  testWidgets('codice scaduto mostra il messaggio dedicato', (tester) async {
    codiceLancia(CodiceInvitoScadutoException());
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK2A2B2');

    expect(find.text('Codice scaduto'), findsOneWidget);
    expect(find.textContaining('nuovo invito'), findsOneWidget);
  });

  // Preparazione: il Giocatore e' gia' membro della lega del codice.
  // Esito atteso (D17): "Sei gia' membro di questa lega", nessuna nuova
  // adesione, si resta sul modulo.
  testWidgets('gia\' membro: messaggio sotto il campo', (tester) async {
    codiceLancia(GiocatoreGiaMembroException());
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK2A2B2');

    expect(find.text(GiocatoreGiaMembroException().message), findsOneWidget);
    expect(find.byKey(const Key('form_adesione_lega_codice')), findsOneWidget);
  });

  // Preparazione: la lega dell'invito non esiste piu'.
  // Esito atteso: "Lega non trovata", nessuna iscrizione.
  testWidgets('lega non trovata mostra il messaggio dedicato', (tester) async {
    codiceLancia(LegaNonTrovataException());
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK2A2B2');

    expect(find.text('Lega non trovata'), findsOneWidget);
  });

  // Preparazione: la RPC rifiuta l'operazione per mancanza di permessi.
  // Esito atteso: il messaggio dell'AppException sopra il pulsante.
  testWidgets('permesso negato mostra il messaggio del Control', (
    tester,
  ) async {
    codiceLancia(AppException.permission());
    await _apri(tester, control, '/leghe/unisciti');

    await _conferma(tester, 'KCK2A2B2');

    expect(find.text(AppException.permission().message), findsOneWidget);
  });

  // Preparazione: il Giocatore apre un link d'invito valido.
  // Esito atteso (RF_LEG_2, RNF_U_2): codice gia' compilato e non
  // modificabile, il Control riceve il link intero, si apre la lega.
  testWidgets('link valido: basta confermare e si apre la lega', (
    tester,
  ) async {
    when(
      () => control.uniscitiConLink(
        linkInvito: _linkValido,
        idGiocatore: idGiocatoreFinto,
      ),
    ).thenAnswer((_) async => _amiciDelCalcetto);
    await _apri(tester, control, '/lega/invito/KCK2A2B2');

    expect(find.text('KCK2A2B2'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('form_adesione_lega_codice')))
          .readOnly,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('form_adesione_lega_conferma')));
    await tester.pumpAndSettle();

    verify(
      () => control.uniscitiConLink(
        linkInvito: _linkValido,
        idGiocatore: idGiocatoreFinto,
      ),
    ).called(1);
    verifyNever(
      () => control.uniscitiConCodice(
        codiceInvito: any(named: 'codiceInvito'),
        idGiocatore: any(named: 'idGiocatore'),
      ),
    );
    expect(find.text('Amici del Calcetto'), findsOneWidget);
  });

  // Preparazione: link d'invito scaduto o non valido.
  // Esito atteso (UC_LEG_1 E2): "Link non valido"; "Riprova inserimento"
  // passa al codice scritto a mano, con il campo vuoto.
  testWidgets('link non valido mostra UI_LEG_5 e poi il campo vuoto', (
    tester,
  ) async {
    when(
      () => control.uniscitiConLink(
        linkInvito: any(named: 'linkInvito'),
        idGiocatore: any(named: 'idGiocatore'),
      ),
    ).thenThrow(LinkInvitoNonValidoException());
    await _apri(tester, control, '/lega/invito/EXPIRED9');

    await tester.tap(find.byKey(const Key('form_adesione_lega_conferma')));
    await tester.pumpAndSettle();
    expect(find.text('Link non valido'), findsOneWidget);

    await tester.tap(find.byKey(const Key('form_adesione_lega_riprova')));
    await tester.pumpAndSettle();
    final TextField campo = tester.widget<TextField>(
      find.byKey(const Key('form_adesione_lega_codice')),
    );
    expect(campo.readOnly, isFalse);
    expect(campo.controller!.text, isEmpty);
  });

  // Preparazione: Giocatore nella sezione Leghe con un codice valido.
  // Esito atteso (RNF_U_2): unito alla lega in 3 interazioni: "Unisciti",
  // scrittura del codice, "Conferma e unisciti".
  testWidgets('dalla sezione Leghe ci si unisce in 3 interazioni', (
    tester,
  ) async {
    when(
      () => control.uniscitiConCodice(
        codiceInvito: 'KCK2A2B2',
        idGiocatore: idGiocatoreFinto,
      ),
    ).thenAnswer((_) async => _amiciDelCalcetto);
    await _apri(tester, control, '/leghe');

    await tester.tap(find.byKey(const Key('vista_leghe_unisciti')));
    await tester.pumpAndSettle();
    await _conferma(tester, 'KCK2A2B2');

    expect(
      find.text('Ti sei unito alla lega «Amici del Calcetto»'),
      findsOneWidget,
    );
  });
}
