// Test indipendenti del tester su FormAdesioneLega (KCK-312, RF_LEG_2,
// UI_LEG_4 e UI_LEG_5). Gli esiti attesi vengono SOLO dalla specifica:
// UC_LEG_1 (passi 6-7, E2, exit condition), DECISIONI_RAD D17 (gia' membro)
// e D29 (codice di 8 caratteri), RNF_U_2 (massimo 3 interazioni, nessun dato
// da reinserire) e gli oracoli GUI dei TC_2.2_3..9 della TCS §1.2.2.
// I TC_2.2_* veri sono test di sistema di un altro ticket: qui il
// GestioneAdesioneControl e' finto (mocktail) e i test NON portano l'id dei
// TC. Dopo ogni operazione si controlla anche lo stato: rotta corrente,
// chiamate al Control, schermata mostrata.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/errors/app_exception.dart';
import 'package:kickly/core/provider/gestione_lega_provider.dart';
import 'package:kickly/core/router/app_router.dart';
import 'package:kickly/features/leghe/domain/gestione_adesione_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';
import 'package:kickly/features/leghe/presentation/form_adesione_lega.dart';
import 'package:mocktail/mocktail.dart';

import 'control_finto.dart';

/// GestioneAdesioneControl finto: ogni test decide risposta o eccezione.
class _AdesioneFinta extends Mock implements GestioneAdesioneControl {}

/// Lega dei test case della TCS §1.2.2 (dati fittizi).
const Lega _amiciDelCalcetto = Lega(
  id: '00000000-0000-4000-8000-000000000401',
  nome: 'Amici del Calcetto',
  tipologiaMatch: TipologiaMatch.cinqueVsCinque,
  privacy: PrivacyLega.privata,
  codiceInvito: 'KCK2A2B2',
);

const Key _campoCodice = Key('form_adesione_lega_codice');
const Key _pulsanteConferma = Key('form_adesione_lega_conferma');
const Key _pulsanteRiprova = Key('form_adesione_lega_riprova');

/// Messaggio di D17, tollerando "gia'" scritto con l'accento ("già").
final RegExp _messaggioGiaMembro = RegExp("Sei gi(à|a') membro di questa lega");

/// Avvia l'app autenticata sulla rotta [percorso] con i Control finti e
/// restituisce il router, per leggere la rotta dopo l'operazione.
Future<AppRouter> _apri(
  WidgetTester tester,
  GestioneAdesioneControl adesione,
  String percorso,
) async {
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
          GestioneLegaControlFinto(),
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
  return appRouter;
}

/// Rotta mostrata in questo momento.
String _rotta(AppRouter appRouter) =>
    appRouter.router.routerDelegate.currentConfiguration.uri.path;

/// Scrive [codice] nel campo e preme "Conferma e unisciti".
Future<void> _scriviEConferma(WidgetTester tester, String codice) async {
  await tester.enterText(find.byKey(_campoCodice), codice);
  await tester.pump();
  await tester.tap(find.byKey(_pulsanteConferma));
  await tester.pumpAndSettle();
}

/// True se a schermo c'e' un Text il cui contenuto soddisfa [criterio].
bool _testoPresente(WidgetTester tester, bool Function(String) criterio) =>
    tester
        .widgetList<Text>(find.byType(Text))
        .any((Text t) => t.data != null && criterio(t.data!));

/// Riporta l'utente al campo del codice: se e' mostrata la schermata di
/// errore (UI_LEG_5) preme "Riprova inserimento", altrimenti il campo e'
/// gia' visibile.
Future<void> _tornaAlCampo(WidgetTester tester) async {
  if (find.byKey(_pulsanteRiprova).evaluate().isNotEmpty) {
    await tester.tap(find.byKey(_pulsanteRiprova));
    await tester.pumpAndSettle();
  }
}

void main() {
  late _AdesioneFinta control;

  setUp(() => control = _AdesioneFinta());

  /// Fa lanciare [errore] a uniscitiConCodice per qualsiasi codice.
  void codiceLancia(Object errore) => when(
    () => control.uniscitiConCodice(
      codiceInvito: any(named: 'codiceInvito'),
      idGiocatore: any(named: 'idGiocatore'),
    ),
  ).thenThrow(errore);

  /// Fa lanciare [errore] a uniscitiConLink per qualsiasi link.
  void linkLancia(Object errore) => when(
    () => control.uniscitiConLink(
      linkInvito: any(named: 'linkInvito'),
      idGiocatore: any(named: 'idGiocatore'),
    ),
  ).thenThrow(errore);

  /// Nessuna adesione registrata e nessuna lega aperta: la procedura di
  /// unione e' interrotta (UC_LEG_1 E2 / exit condition on failure).
  void verificaNessunaAdesione(AppRouter appRouter, String rottaIniziale) {
    expect(_rotta(appRouter), rottaIniziale);
    expect(find.textContaining('Ti sei unito'), findsNothing);
    expect(find.text('Amici del Calcetto'), findsNothing);
  }

  group('UC_LEG_1 passi 6-7: adesione con codice valido', () {
    // Preparazione: Giocatore autenticato nella sezione Leghe, non membro di
    // "Amici del Calcetto"; il Control accetta il codice KCK2A2B2.
    // Esito atteso (UC_LEG_1 passo 7, oracolo GUI di TC_2.2_6): il Control
    // riceve una sola richiesta con codice e Giocatore autenticato, si apre
    // la schermata della lega con un messaggio di conferma.
    // Perche': e' il flusso principale dell'adesione.
    testWidgets('codiceValido_unisceUnaVoltaEApreLaLegaConConferma', (
      tester,
    ) async {
      when(
        () => control.uniscitiConCodice(
          codiceInvito: 'KCK2A2B2',
          idGiocatore: idGiocatoreFinto,
        ),
      ).thenAnswer((_) async => _amiciDelCalcetto);
      final AppRouter router = await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, 'KCK2A2B2');

      verify(
        () => control.uniscitiConCodice(
          codiceInvito: 'KCK2A2B2',
          idGiocatore: idGiocatoreFinto,
        ),
      ).called(1);
      verifyNever(
        () => control.uniscitiConLink(
          linkInvito: any(named: 'linkInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      );
      // Stato dopo: dashboard della lega aperta, modulo chiuso, conferma.
      expect(_rotta(router), '/leghe/${_amiciDelCalcetto.id}');
      expect(find.byType(FormAdesioneLega), findsNothing);
      expect(find.text('Amici del Calcetto'), findsWidgets);
      expect(find.textContaining('Ti sei unito'), findsOneWidget);
    });

    // Preparazione: codice di 8 caratteri come da D29 (es. KCK78X9P).
    // Esito atteso (D29): il codice arriva al Control intero, senza tagli.
    // Perche': un campo troppo corto renderebbe impossibile usare codici
    // validi generati da GestioneLegaControl.
    testWidgets('codiceDiOttoCaratteri_arrivaInteroAlControl', (tester) async {
      when(
        () => control.uniscitiConCodice(
          codiceInvito: any(named: 'codiceInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).thenAnswer((_) async => _amiciDelCalcetto);
      await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, 'KCK78X9P');

      final List<dynamic> inviati = verify(
        () => control.uniscitiConCodice(
          codiceInvito: captureAny(named: 'codiceInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).captured;
      expect(inviati, hasLength(1));
      expect((inviati.single as String).trim().toUpperCase(), 'KCK78X9P');
    });

    // Preparazione: il Control risponde in ritardo; l'utente preme due volte.
    // Esito atteso (D17 "nessuna nuova adesione", TC_2.2_5 "evita
    // l'iscrizione duplicata"): una sola richiesta di adesione.
    // Perche': un doppio tap non deve generare due adesioni.
    testWidgets('doppioTapDuranteLaRichiesta_unaSolaAdesione', (tester) async {
      final Completer<Lega> risposta = Completer<Lega>();
      when(
        () => control.uniscitiConCodice(
          codiceInvito: any(named: 'codiceInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).thenAnswer((_) => risposta.future);
      await _apri(tester, control, '/leghe/unisciti');

      await tester.enterText(find.byKey(_campoCodice), 'KCK2A2B2');
      await tester.pump();
      await tester.tap(find.byKey(_pulsanteConferma));
      await tester.pump();
      await tester.tap(find.byKey(_pulsanteConferma), warnIfMissed: false);
      await tester.pump();

      risposta.complete(_amiciDelCalcetto);
      await tester.pumpAndSettle();

      verify(
        () => control.uniscitiConCodice(
          codiceInvito: any(named: 'codiceInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).called(1);
    });
  });

  group('UC_LEG_1 E2: codice errato o scaduto', () {
    // Preparazione: codice "KCK9Z9Z9" inesistente (oracolo GUI di TC_2.2_4).
    // Esito atteso (UC_LEG_1 E2): errore notificato, procedura interrotta
    // (nessuna adesione, nessuna lega aperta), richiesta di un nuovo
    // inserimento: il campo torna disponibile e modificabile e un nuovo
    // codice valido viene inviato al Control.
    // Perche': E2 chiede esplicitamente di poter reinserire il codice.
    testWidgets('codiceInesistente_erroreNessunaAdesioneENuovoInserimento', (
      tester,
    ) async {
      when(
        () => control.uniscitiConCodice(
          codiceInvito: 'KCK9Z9Z9',
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).thenThrow(CodiceInvitoNonValidoException());
      when(
        () => control.uniscitiConCodice(
          codiceInvito: 'KCK2A2B2',
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).thenAnswer((_) async => _amiciDelCalcetto);
      final AppRouter router = await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, 'KCK9Z9Z9');

      // Errore notificato: il codice "non e' valido" (TC_2.2_4).
      expect(
        _testoPresente(
          tester,
          (String s) => s.toLowerCase().contains('non valid'),
        ),
        isTrue,
      );
      verificaNessunaAdesione(router, '/leghe/unisciti');

      // Nuovo inserimento richiesto da E2.
      await _tornaAlCampo(tester);
      expect(find.byKey(_campoCodice), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(_campoCodice)).readOnly,
        isFalse,
      );
      await _scriviEConferma(tester, 'KCK2A2B2');

      verify(
        () => control.uniscitiConCodice(
          codiceInvito: 'KCK2A2B2',
          idGiocatore: idGiocatoreFinto,
        ),
      ).called(1);
      expect(_rotta(router), '/leghe/${_amiciDelCalcetto.id}');
    });

    // Preparazione: codice esistente ma scaduto (D29: 7 giorni).
    // Esito atteso (UC_LEG_1 E2, TC_2.2_4 "non e' valido o e' scaduto"):
    // errore che parla di scadenza, nessuna adesione, campo di nuovo
    // disponibile per un altro codice.
    // Perche': E2 copre esplicitamente anche il codice scaduto.
    testWidgets('codiceScaduto_erroreNessunaAdesioneENuovoInserimento', (
      tester,
    ) async {
      codiceLancia(CodiceInvitoScadutoException());
      final AppRouter router = await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, 'KCK2A2B2');

      expect(
        _testoPresente(tester, (String s) => s.toLowerCase().contains('scad')),
        isTrue,
      );
      verificaNessunaAdesione(router, '/leghe/unisciti');

      await _tornaAlCampo(tester);
      expect(find.byKey(_campoCodice), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byKey(_campoCodice)).readOnly,
        isFalse,
      );
    });

    // Preparazione: codice "@@@" con formato non valido (oracolo GUI di
    // TC_2.2_3); il Control finto lo rifiuta come non valido.
    // Esito atteso (TC_2.2_3): la richiesta non va a buon fine e compare un
    // messaggio che dice che il codice non e' valido; nessuna adesione.
    // Perche': un formato sbagliato non deve mai portare a un'iscrizione e
    // l'utente deve sapere perche'.
    testWidgets('formatoNonValido_messaggioDiErroreENessunaAdesione', (
      tester,
    ) async {
      codiceLancia(CodiceInvitoNonValidoException());
      final AppRouter router = await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, '@@@');

      expect(
        _testoPresente(
          tester,
          (String s) => s.toLowerCase().contains('non valid'),
        ),
        isTrue,
      );
      verificaNessunaAdesione(router, '/leghe/unisciti');
    });

    // Preparazione: rete assente durante la conferma.
    // Esito atteso (UC_LEG_1 exit condition on failure): la procedura
    // fallisce, l'utente resta sul modulo senza modifiche ai dati e con il
    // codice ancora scritto.
    // Perche': un errore tecnico non deve far perdere quanto inserito.
    testWidgets('erroreDiRete_restaSulModuloSenzaAdesione', (tester) async {
      codiceLancia(AppException.network());
      final AppRouter router = await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, 'KCK2A2B2');

      expect(find.text(AppException.network().message), findsOneWidget);
      verificaNessunaAdesione(router, '/leghe/unisciti');
      expect(find.byType(FormAdesioneLega), findsOneWidget);
    });
  });

  group('D17: giocatore gia\' membro', () {
    // Preparazione: il Giocatore e' gia' membro della lega del codice
    // KCK2A2B2 (oracolo GUI di TC_2.2_5).
    // Esito atteso (D17): messaggio "Sei gia' membro di questa lega",
    // nessuna nuova adesione (nessuna conferma, nessuna navigazione).
    // Perche': D17 fissa il testo del messaggio e vieta la doppia adesione.
    testWidgets('codiceDiLegaGiaPosseduta_messaggioD17ENessunaAdesione', (
      tester,
    ) async {
      codiceLancia(GiocatoreGiaMembroException());
      final AppRouter router = await _apri(tester, control, '/leghe/unisciti');

      await _scriviEConferma(tester, 'KCK2A2B2');

      expect(
        _testoPresente(tester, (String s) => _messaggioGiaMembro.hasMatch(s)),
        isTrue,
      );
      verificaNessunaAdesione(router, '/leghe/unisciti');
      verify(
        () => control.uniscitiConCodice(
          codiceInvito: any(named: 'codiceInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).called(1);
    });

    // Preparazione: il Giocatore, gia' membro, apre il link d'invito attivo
    // di KCK2A2B2 e conferma (oracolo GUI di TC_2.2_8).
    // Esito atteso (D17): stesso messaggio, nessuna doppia appartenenza.
    // Perche': D17 vale per codice E link.
    testWidgets('linkDiLegaGiaPosseduta_messaggioD17ENessunaAdesione', (
      tester,
    ) async {
      linkLancia(GiocatoreGiaMembroException());
      final AppRouter router = await _apri(
        tester,
        control,
        '/lega/invito/KCK2A2B2',
      );

      await tester.tap(find.byKey(_pulsanteConferma));
      await tester.pumpAndSettle();

      expect(
        _testoPresente(tester, (String s) => _messaggioGiaMembro.hasMatch(s)),
        isTrue,
      );
      verificaNessunaAdesione(router, '/lega/invito/KCK2A2B2');
    });
  });

  group('RF_LEG_2 / RNF_U_2: adesione tramite link', () {
    // Preparazione: Giocatore non membro apre il link d'invito attivo di
    // KCK2A2B2 (oracolo GUI di TC_2.2_9).
    // Esito atteso (UC_LEG_1 passo 6 "conferma l'adesione", RNF_U_2):
    // all'apertura il codice e' gia' mostrato e nessuna adesione parte
    // senza conferma; con una sola pressione il Control riceve il link e
    // il Giocatore autenticato e si apre la lega con la conferma.
    // Perche': il link non deve far reinserire il codice ma l'adesione
    // resta un'azione esplicita dell'utente.
    testWidgets('linkValido_codiceGiaCompilatoEUnaSolaConferma', (
      tester,
    ) async {
      when(
        () => control.uniscitiConLink(
          linkInvito: any(named: 'linkInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).thenAnswer((_) async => _amiciDelCalcetto);
      final AppRouter router = await _apri(
        tester,
        control,
        '/lega/invito/KCK2A2B2',
      );

      // Prima della conferma: codice visibile, nessuna chiamata.
      expect(find.text('KCK2A2B2'), findsOneWidget);
      verifyZeroInteractions(control);

      await tester.tap(find.byKey(_pulsanteConferma));
      await tester.pumpAndSettle();

      final List<dynamic> catturati = verify(
        () => control.uniscitiConLink(
          linkInvito: captureAny(named: 'linkInvito'),
          idGiocatore: idGiocatoreFinto,
        ),
      ).captured;
      expect(catturati.single as String, contains('KCK2A2B2'));
      expect(_rotta(router), '/leghe/${_amiciDelCalcetto.id}');
      expect(find.textContaining('Ti sei unito'), findsOneWidget);
    });

    // Preparazione: link d'invito scaduto o revocato (/lega/invito/
    // expired99, oracolo GUI di TC_2.2_7).
    // Esito atteso (UC_LEG_1 E2, TC_2.2_7): accesso alla lega bloccato e
    // messaggio che il link non e' piu' valido.
    // Perche': un link scaduto non deve aprire ne' iscrivere alla lega.
    testWidgets('linkScaduto_messaggioLinkNonValidoENessunaAdesione', (
      tester,
    ) async {
      linkLancia(LinkInvitoNonValidoException());
      final AppRouter router = await _apri(
        tester,
        control,
        '/lega/invito/expired99',
      );

      await tester.tap(find.byKey(_pulsanteConferma));
      await tester.pumpAndSettle();

      expect(
        _testoPresente(tester, (String s) {
          final String t = s.toLowerCase();
          return t.contains('link') && t.contains('valid');
        }),
        isTrue,
      );
      verificaNessunaAdesione(router, '/lega/invito/expired99');
    });
  });

  group('RNF_U_2: massimo 3 interazioni, nessun dato reinserito', () {
    // Preparazione: Giocatore autenticato nella sezione Leghe con il codice
    // valido KCK2A2B2.
    // Esito atteso (RNF_U_2): unito alla lega in al massimo 3 interazioni
    // (contate qui una per una) e il modulo chiede solo il codice: il
    // Giocatore non reinserisce dati gia' forniti (l'id arriva dalla
    // sessione).
    // Perche': RNF_U_2 / DG7 fissano il limite di interazioni.
    testWidgets('daSezioneLeghe_unitoInAlMassimoTreInterazioni', (
      tester,
    ) async {
      when(
        () => control.uniscitiConCodice(
          codiceInvito: any(named: 'codiceInvito'),
          idGiocatore: any(named: 'idGiocatore'),
        ),
      ).thenAnswer((_) async => _amiciDelCalcetto);
      final AppRouter router = await _apri(tester, control, '/leghe');
      int interazioni = 0;

      await tester.tap(find.byKey(const Key('vista_leghe_unisciti')));
      interazioni++;
      await tester.pumpAndSettle();

      // Un solo campo da compilare: il codice.
      expect(find.byType(TextField), findsOneWidget);

      await tester.enterText(find.byKey(_campoCodice), 'KCK2A2B2');
      interazioni++;
      await tester.pump();
      await tester.tap(find.byKey(_pulsanteConferma));
      interazioni++;
      await tester.pumpAndSettle();

      expect(interazioni, lessThanOrEqualTo(3));
      verify(
        () => control.uniscitiConCodice(
          codiceInvito: any(named: 'codiceInvito'),
          idGiocatore: idGiocatoreFinto,
        ),
      ).called(1);
      expect(_rotta(router), '/leghe/${_amiciDelCalcetto.id}');
      expect(find.textContaining('Ti sei unito'), findsOneWidget);
    });

    // Preparazione: il Giocatore apre il link d'invito valido.
    // Esito atteso (RNF_U_2): il codice del link e' gia' nel campo e non va
    // riscritto; il pulsante di conferma e' subito attivo.
    // Perche': "senza richiedere di reinserire dati gia' forniti".
    testWidgets('daLink_codiceGiaPresenteEPulsanteAttivo', (tester) async {
      await _apri(tester, control, '/lega/invito/KCK2A2B2');

      final TextField campo = tester.widget<TextField>(
        find.byKey(_campoCodice),
      );
      expect(campo.controller?.text, 'KCK2A2B2');
      final ButtonStyleButton pulsante = tester.widget<ButtonStyleButton>(
        find.byKey(_pulsanteConferma),
      );
      expect(pulsante.onPressed, isNotNull);
    });
  });
}
