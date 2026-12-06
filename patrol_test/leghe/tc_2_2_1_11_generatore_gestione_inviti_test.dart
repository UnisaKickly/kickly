// Test di sistema dell'adesione tramite codice d'invito (RF_LEG_2), eseguiti
// con Patrol sull'app reale e sul backend configurato in config.json.
//
// Comando (dalla radice del repo):
//   patrol test --device emulator-5554 \
//     -t patrol_test/leghe/tc_2_2_1_11_generatore_gestione_inviti_test.dart \
//     --dart-define-from-file=config.json \
//     --dart-define=KICKLY_TEST_EMAIL=<email-admin> \
//     --dart-define=KICKLY_TEST_PASSWORD=<password-admin> \
//     --dart-define=KICKLY_TEST_MEMBER_EMAIL=<email-giocatore> \
//     --dart-define=KICKLY_TEST_MEMBER_PASSWORD=<password-giocatore> \
//     --dart-define=KICKLY_TEST_NON_MEMBER_EMAIL=<email-giocatore-non-membro> \
//     --dart-define=KICKLY_TEST_NON_MEMBER_PASSWORD=<password-giocatore-non-membro> \
//     --dart-define=KICKLY_TEST_NON_MEMBER_NAME=<nome-giocatore-non-membro>
//
// TC_2.2_7, TC_2.2_8 e TC_2.2_9 (accesso da link) stanno ciascuno in un file
// a parte (tc_2_2_7_..., tc_2_2_8_..., tc_2_2_9_...): `openUrl` porta Android
// ad aprire il browser e, se il test non riesce a tornare nell'app, interrompe
// il runner. In un file separato ogni esecuzione è isolata e non impedisce ai
// test case successivi di partire.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:patrol/patrol.dart';

import 'supporto_inviti.dart';

// Registra i test della TCS per il generatore e la gestione degli inviti.
void main() {
  // TC_2.2_1: un Giocatore membro non deve poter condividere l'invito della lega.
  patrolTest('tc_2_2_1_membro_non_amministratore_non_genera_invito', ($) async {
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore membro');
    final ({String nome, String codice}) lega =
        await preparaGiocatoreMembroLegaInviti($);
    await $(DashboardLega).waitUntilVisible();
    await $(lega.nome).waitUntilVisible();

    final Finder pulsanteCondivisione = $('Condividi link');
    if (pulsanteCondivisione.evaluate().isEmpty) {
      expect(
        find.descendant(
          of: find.byType(DashboardLega),
          matching: pulsanteGenerazioneInvito(),
        ),
        findsNothing,
      );
      expect($('Copia codice'), findsNothing);
    } else {
      await $(pulsanteCondivisione).tap();
      await $.pumpAndSettle();

      expect(find.textContaining('amministratore'), findsOneWidget);
      expect(find.text('Link copiato'), findsNothing);
    }
  });

  // TC_2.2_2: l'Amministratore genera un nuovo codice e il relativo link.
  patrolTest('tc_2_2_2_amministratore_genera_invito', ($) async {
    verificaCredenziali(emailAdmin, passwordAdmin, 'Amministratore');
    final ({String nome, String codice}) lega =
        await preparaLegaInvitiPerAmministratore($);
    await $(lega.nome).waitUntilVisible();
    final String codicePrecedente = lega.codice;
    final Finder pulsanteGenerazione = pulsanteGenerazioneInvito();
    await $(pulsanteGenerazione).waitUntilVisible();
    await $(pulsanteGenerazione).tap();
    await $.pumpAndSettle();
    final String codice = codiceInvitoVisibile($);

    expect(codice, isNot(codicePrecedente));
    await $('Copia codice').tap();
    await $(find.text('Codice copiato')).waitUntilVisible();
    final ClipboardData? codiceCopiato = await Clipboard.getData('text/plain');
    expect(codiceCopiato?.text, codice);

    await $('Condividi link').tap();
    await $(find.text('Link copiato')).waitUntilVisible();
    final ClipboardData? linkCopiato = await Clipboard.getData('text/plain');
    expect(linkCopiato?.text, startsWith('https://'));
    expect(linkCopiato?.text, contains(codice));
  });

  // TC_2.2_3: un codice non alfanumerico mostra l'errore senza iscrivere l'utente.
  patrolTest('tc_2_2_3_codice_non_alfanumerico_rifiutato', ($) async {
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    await avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await apriModuloAdesione($);
    await $(const Key('form_adesione_lega_codice'))
        .enterText(codiceNonAlfanumerico);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(const Key('form_adesione_lega_non_valido')).waitUntilVisible();

    expect($('Codice non valido'), findsOneWidget);
    // Oracolo TCS: il messaggio segnala che il FORMATO del codice non è
    // valido. Oggi il Control usa la stessa eccezione per formato errato e
    // codice inesistente (form_adesione_lega.dart): se il testo non parla di
    // formato il test fallisce e va aperto un Bug, il test non si cambia.
    expect(
      find.textContaining('formato'),
      findsOneWidget,
      reason: 'TC_2.2_3: il messaggio deve dire che il formato non è valido.',
    );
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_4: il codice inesistente o scaduto non apre la lega né crea adesioni.
  patrolTest('tc_2_2_4_codice_inesistente_o_scaduto_rifiutato', ($) async {
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    await avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await apriModuloAdesione($);
    await $(const Key('form_adesione_lega_codice'))
        .enterText(codiceInesistente);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(const Key('form_adesione_lega_non_valido')).waitUntilVisible();

    expect($('Codice non valido'), findsOneWidget);
    // Oracolo TCS: il codice inserito «non è valido o è scaduto».
    expect(find.textContaining('non è valido'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_5: il Giocatore già iscritto non viene aggiunto una seconda volta.
  patrolTest('tc_2_2_5_giocatore_gia_membro_non_duplicato', ($) async {
    verificaCredenziali(emailAdmin, passwordAdmin, 'Amministratore');
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    final ({String nome, String codice}) invito = await preparaInvitoPerMembro(
      $,
    );
    await aderisciConCodice($, invito.codice);

    await apriModuloAdesione($);
    await $(const Key('form_adesione_lega_codice')).enterText(invito.codice);
    await $(const Key('form_adesione_lega_conferma')).tap();
    await $(const Key('form_adesione_lega_codice')).waitUntilVisible();

    verificaAvvisoGiaMembro($, invito.nome);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_6: il Giocatore non ancora membro entra con un codice valido.
  patrolTest('tc_2_2_6_giocatore_non_membro_aderisce_con_codice', ($) async {
    verificaCredenziali(emailAdmin, passwordAdmin, 'Amministratore');
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore');
    final ({String nome, String codice}) invito = await preparaInvitoPerMembro(
      $,
    );
    await aderisciConCodice($, invito.codice);

    await $(DashboardLega).waitUntilVisible();
    await $(invito.nome).waitUntilVisible();
    await $(find.text('Ti sei unito alla lega «${invito.nome}»'))
        .waitUntilVisible();

    expect($(invito.nome), findsOneWidget);
  });

  // TC_2.2_10: un Giocatore già iscritto non deve poter aderire di nuovo alla lega pubblica.
  patrolTest('tc_2_2_10_membro_lega_pubblica_non_si_iscrive_due_volte', (
    $,
  ) async {
    verificaCredenziali(emailGiocatore, passwordGiocatore, 'Giocatore membro');
    await avviaEAccedi($, emailGiocatore, passwordGiocatore);
    await apriLeghe($);
    await $(const Key('vista_leghe_cerca_pubbliche')).waitUntilVisible();
    await $(const Key('vista_leghe_cerca_pubbliche')).tap();
    await $(const Key('vista_leghe_ricerca_testo'))
        .enterText(nomeLegaPubblicaTcs);
    await $(nomeLegaPubblicaTcs).waitUntilVisible();
    await $(nomeLegaPubblicaTcs).tap();

    expect(find.textContaining('membro'), findsOneWidget);
    expect($(DashboardLega), findsNothing);
  });

  // TC_2.2_11: un Giocatore non membro deve potersi unire alla lega pubblica.
  patrolTest('tc_2_2_11_non_membro_aderisce_a_lega_pubblica', ($) async {
    verificaCredenziali(
      emailGiocatoreNonMembro,
      passwordGiocatoreNonMembro,
      'Giocatore non membro',
    );
    verificaNomeGiocatoreNonMembro();
    await avviaEAccedi($, emailGiocatoreNonMembro, passwordGiocatoreNonMembro);
    await apriLeghe($);
    await $(const Key('vista_leghe_cerca_pubbliche')).waitUntilVisible();
    await $(const Key('vista_leghe_cerca_pubbliche')).tap();
    await $(const Key('vista_leghe_ricerca_testo'))
        .enterText(nomeLegaPubblicaTcs);
    await $(nomeLegaPubblicaTcs).waitUntilVisible();
    final Finder cardLegaPubblica = find.ancestor(
      of: find.text(nomeLegaPubblicaTcs),
      matching: find.byType(InkWell),
    );
    expect(cardLegaPubblica, findsOneWidget);
    await $(cardLegaPubblica).tap();

    await $(DashboardLega)
        .waitUntilVisible(timeout: const Duration(seconds: 30));
    await $(nomeLegaPubblicaTcs).waitUntilVisible();
    await $(nomeGiocatoreNonMembro).waitUntilVisible();
  });
}
