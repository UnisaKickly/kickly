// Test di sistema Patrol RF_POS_1, basati sui dieci oracoli di
// docs/test/C12_TCS.md §1.4.1 e sui vincoli di docs/test/patrol.md.
//
// Il TC_4.1_3 non è automatizzato: la UI non offre a un non partecipante un
// percorso per aprire il dettaglio di una partita conclusa.
//
// Esecuzione: patrol test --device <id> -t
// patrol_test/voto_notifiche/tc_4_1_voto_mvp_test.dart
// --dart-define-from-file=config.json. Il config deve puntare a Supabase
// locale e contenere KICKLY_TEST_SERVICE_ROLE_KEY; mai usare il backend online.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/app.dart';
import 'package:kickly/features/partite/presentation/dettaglio_partita.dart';
import 'package:kickly/features/voto_notifiche/presentation/form_voto_mvp.dart';
import 'package:kickly/main.dart' as app;
import 'package:patrol/patrol.dart';

import 'dati_prova_voto_mvp.dart';

const Key _chiaveEmail = Key('form_login_email');
const Key _chiavePassword = Key('form_login_password');
const Key _chiaveAccedi = Key('form_login_accedi');
const Key _chiaveConfermaVoto = Key('form_voto_mvp_conferma');
const Key _chiaveErroreVoto = Key('form_voto_mvp_errore');

/// Registra i nove test di sistema Patrol eseguibili per il requisito RF_POS_1.
void main() {
  // TC_4.1_1: la perdita di rete all'apertura del dettaglio non registra voti.
  patrolTest('tc_4_1_1_errore_connessione_apertura_dettaglio', ($) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriListaPartite($, disputate: true);
    final PatrolFinder partita = _cardPartita($, scenario);
    await partita.scrollTo(
      view: find.byKey(const Key('dashboard_partite')),
      description: 'Partita conclusa prevista da TC_4.1_1',
    );

    await _senzaConnessione($, () async {
      await partita.tap();
      await $(find.byType(SnackBar)).waitUntilVisible();
      expect(find.textContaining('Problema di connessione'), findsOneWidget);
      expect(find.textContaining('riprova'), findsOneWidget);
      expect($(DettaglioPartita), findsNothing);
    });

    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_2: una partita non conclusa non espone il comando per votare.
  patrolTest('tc_4_1_2_partita_non_conclusa_nessun_comando_voto', ($) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Confermata',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario);

    await _attendiCaricamentoDettaglio($);
    expect($("Vota l'MVP"), findsNothing);
    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_3 non eseguibile da UI: l'app consente di aprire il dettaglio
  // concluso dalla lista personale solo ai partecipanti. Lo storico della
  // lega mostra le partite concluse ma le sue righe non aprono il dettaglio;
  // la lista pubblica contiene solo partite Aperte future. Senza un percorso
  // UI per il non partecipante, il test non potrebbe raggiungere l'oracolo
  // TCS; il caso va segnalato nel ticket e non sostituito con un test diverso.

  // TC_4.1_4: una votazione scaduta non deve rendere disponibile il comando.
  patrolTest('tc_4_1_4_votazione_chiusa_comando_non_disponibile', ($) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: false,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);

    await _attendiCaricamentoDettaglio($);
    expect($("Vota l'MVP"), findsNothing);
    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_5: il secondo voto è rifiutato e la preferenza precedente resta.
  patrolTest('tc_4_1_5_voto_gia_espresso_rifiuta_secondo_voto', ($) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
      votoPrecedente: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);
    await _apriSezioneVoto($);
    await _selezionaGiocatore($, scenario.idPartecipazioneMarco);
    await $(_chiaveConfermaVoto).tap();
    await $(_chiaveErroreVoto).scrollTo(
      view: find.byType(ListView),
      description: 'Messaggio di rifiuto del secondo voto',
    );
    await $(_chiaveErroreVoto).waitUntilVisible();

    expect($(_chiaveErroreVoto).text, contains('espresso'));
    expect(await scenario.votoDiDavide(), scenario.idLuca);
  });

  // TC_4.1_6: la conferma senza selezione non registra alcuna preferenza.
  patrolTest('tc_4_1_6_conferma_senza_selezione_non_registra_voto', ($) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);
    await _apriSezioneVoto($);
    await $(_chiaveConfermaVoto).tap();
    await $(_chiaveErroreVoto).scrollTo(
      view: find.byType(ListView),
      description: 'Messaggio per la selezione mancante',
    );
    await $(_chiaveErroreVoto).waitUntilVisible();

    expect($('Voto registrato'), findsNothing);
    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_7: il Votante non compare tra i giocatori selezionabili.
  patrolTest('tc_4_1_7_votante_escluso_da_elenco_giocatori', ($) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);
    await _apriSezioneVoto($);

    expect(
      $(Key('form_voto_mvp_giocatore_${scenario.idPartecipazioneLuca}')),
      findsOneWidget,
    );
    expect(
      $(Key('form_voto_mvp_giocatore_${scenario.idPartecipazioneDavide}')),
      findsNothing,
    );
    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_8: Paolo, non partecipante, non è tra i giocatori votabili.
  patrolTest('tc_4_1_8_giocatore_non_partecipante_escluso_da_elenco', (
    $,
  ) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);
    await _apriSezioneVoto($);
    await _selezionaGiocatore($, scenario.idUltimaPartecipazione);

    // Legge tutte le righe configurate, incluse quelle fuori viewport.
    final ListView listaVotabili = $.tester.widget<ListView>(
      find.byType(ListView),
    );
    final SliverChildListDelegate delegate =
        listaVotabili.childrenDelegate as SliverChildListDelegate;
    const String prefissoChiaveRiga = 'form_voto_mvp_giocatore_';
    final List<String> idPartecipazioniMostrate = delegate.children
        .whereType<Semantics>()
        .map((Semantics riga) => riga.child)
        .whereType<Card>()
        .map((Card scheda) => scheda.child)
        .whereType<InkWell>()
        .map((InkWell riga) => riga.key)
        .whereType<ValueKey<String>>()
        .map((ValueKey<String> chiave) => chiave.value)
        .where((String chiave) => chiave.startsWith(prefissoChiaveRiga))
        .map((String chiave) => chiave.substring(prefissoChiaveRiga.length))
        .toList(growable: false);
    expect(
      idPartecipazioniMostrate,
      unorderedEquals(scenario.idPartecipazioniVotabiliAttese),
    );
    expect(scenario.idPartecipazionePerGiocatore(scenario.idPaolo), isNull);
    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_9: la connessione persa prima della conferma non salva il voto.
  patrolTest('tc_4_1_9_errore_connessione_conferma_non_registra_voto', (
    $,
  ) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);
    await _apriSezioneVoto($);
    await _selezionaGiocatore($, scenario.idPartecipazioneLuca);

    await _senzaConnessione($, () async {
      await $(_chiaveConfermaVoto).tap();
      await $(_chiaveErroreVoto).scrollTo(
        view: find.byType(ListView),
        description: 'Messaggio di errore di connessione',
      );
      await $(_chiaveErroreVoto).waitUntilVisible();
      expect($(_chiaveErroreVoto).text, contains('Problema di connessione'));
      expect($(_chiaveErroreVoto).text, contains('riprova'));
      expect($('Voto registrato'), findsNothing);
    });

    expect(await scenario.votoDiDavide(), isNull);
  });

  // TC_4.1_10: il voto a Luca viene salvato, contato e confermato a schermo.
  patrolTest('tc_4_1_10_voto_salvato_conferma_e_conteggio_aggiornato', (
    $,
  ) async {
    final ScenarioVotoMVP scenario = await _preparaScenario(
      statoPartita: 'Conclusa',
      votazioneAperta: true,
    );
    await _avviaAppEAccedi($, scenario);
    await _apriPartitaDaLista($, scenario, disputate: true);
    await _apriSezioneVoto($);
    await _selezionaGiocatore($, scenario.idPartecipazioneLuca);
    await $(_chiaveConfermaVoto).tap();
    await $('Voto registrato').waitUntilVisible();

    expect(await scenario.votoDiDavide(), scenario.idLuca);
    expect(await scenario.votiPerLuca(), 1);
  });
}

/// Crea lo scenario isolato per il TC e lo registra per la pulizia a fine test.
Future<ScenarioVotoMVP> _preparaScenario({
  required String statoPartita,
  required bool votazioneAperta,
  bool votoPrecedente = false,
}) async {
  final ScenarioVotoMVP scenario = ScenarioVotoMVP.nuovo();
  addTearDown(scenario.pulisci);
  await scenario.prepara(
    statoPartita: statoPartita,
    votazioneAperta: votazioneAperta,
    votoPrecedente: votoPrecedente,
  );
  return scenario;
}

/// Avvia l'app reale e accede con il Giocatore previsto dalla fixture.
Future<void> _avviaAppEAccedi(
  PatrolIntegrationTester $,
  ScenarioVotoMVP scenario,
) async {
  await app.main();
  await $.pumpAndSettle();
  expect($(SchermataIniziale), findsOneWidget);
  await $(SchermataIniziale.chiaveAccedi).tap();
  await $(_chiaveEmail).waitUntilVisible();
  await $(_chiaveEmail).enterText(scenario.emailVotante);
  await $(_chiavePassword).enterText(passwordProvaVotoMvp);
  await $(_chiaveAccedi).tap();
  await $(const Key('dashboard_card_giocatore')).waitUntilVisible();
}

/// Apre la sezione Partite e seleziona il filtro adatto allo stato della fixture.
Future<void> _apriListaPartite(
  PatrolIntegrationTester $, {
  bool disputate = false,
}) async {
  await $('Partite').tap();
  await $(const Key('dashboard_partite')).waitUntilVisible();
  if (disputate) {
    await $(const Key('dashboard_filtro_disputate')).tap();
  }
}

/// Apre il dettaglio della partita di prova dalla lista Partite.
Future<void> _apriPartitaDaLista(
  PatrolIntegrationTester $,
  ScenarioVotoMVP scenario, {
  bool disputate = false,
}) async {
  await _apriListaPartite($, disputate: disputate);
  final PatrolFinder partita = _cardPartita($, scenario);
  await partita.scrollTo(
    view: find.byKey(const Key('dashboard_partite')),
    description: 'Partita fittizia della sessione Patrol',
  );
  await partita.tap();
  await $(DettaglioPartita).waitUntilVisible();
}

/// Attende che il dettaglio abbia finito di caricare prima di asserire
/// l'ASSENZA di un comando: senza questa attesa `findsNothing` potrebbe passare
/// solo perche' il pulsante non e' ancora comparso. La barra di avanzamento
/// della squadra compare a stream posti letto e il `pumpAndSettle` chiude il
/// FutureBuilder di "Vota l'MVP".
Future<void> _attendiCaricamentoDettaglio(PatrolIntegrationTester $) async {
  await $(const ValueKey('dettaglio_partita_squadra')).waitUntilVisible();
  await $(LinearProgressIndicator).waitUntilVisible();
  await $.pumpAndSettle();
}

/// Costruisce il finder della card associata all'identificativo fittizio.
PatrolFinder _cardPartita(
  PatrolIntegrationTester $,
  ScenarioVotoMVP scenario,
) => $(Key('dashboard_partita_${scenario.idPartita}'));

/// Apre il selettore MVP partendo dal dettaglio della partita.
Future<void> _apriSezioneVoto(PatrolIntegrationTester $) async {
  await $("Vota l'MVP").tap();
  await $(FormVotoMVP).waitUntilVisible();
  await $(const Key('form_voto_mvp_apri')).tap();
  await $('CONVOCATI DELLA PARTITA').waitUntilVisible();
}

/// Seleziona un partecipante identificato dalla sua fixture usando scrollTo.
Future<void> _selezionaGiocatore(
  PatrolIntegrationTester $,
  String idPartecipazione,
) async {
  final PatrolFinder giocatore = $(
    Key('form_voto_mvp_giocatore_$idPartecipazione'),
  );
  await giocatore.scrollTo(
    view: find.byType(ListView),
    description: 'Partecipante della partita da votare',
  );
  await giocatore.tap();
}

/// Disattiva Wi-Fi e dati mobili con i comandi Patrol e li ripristina anche
/// quando le asserzioni del blocco di test falliscono.
Future<void> _senzaConnessione(
  PatrolIntegrationTester $,
  Future<void> Function() azione,
) async {
  bool wifiDisattivato = false;
  bool datiMobiliDisattivati = false;
  try {
    await $.platform.mobile.disableWifi();
    wifiDisattivato = true;
    await $.platform.mobile.disableCellular();
    datiMobiliDisattivati = true;
    await azione();
  } finally {
    try {
      if (datiMobiliDisattivati) {
        await $.platform.mobile.enableCellular();
      }
    } finally {
      if (wifiDisattivato) {
        await $.platform.mobile.enableWifi();
      }
    }
  }
}
