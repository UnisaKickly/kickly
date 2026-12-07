// Routing condiviso dell'app Kickly (infrastruttura, KCK-194).
//
// Il router decide quale schermata mostrare in base allo stato della sessione,
// letto da un'interfaccia SessioneProvider: cosi' non dipende da nessun SDK
// esterno (DG9 Portabilita' e modificabilita', SDD v1.4 §1.2) e nei test si
// usa una sessione finta. L'implementazione vera e' SessioneAutenticazione
// (lib/core/provider/autenticazione_provider.dart), sopra AutenticazioneControl.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app.dart';
import '../../features/leghe/domain/gestione_lega_control.dart';
import '../../features/leghe/domain/lega.dart';
import '../../features/leghe/presentation/dashboard_lega.dart';
import '../../features/leghe/presentation/form_adesione_lega.dart';
import '../../features/leghe/presentation/form_lega.dart';
import '../../features/leghe/presentation/vista_leghe.dart';
import '../../features/pagamenti/presentation/interfaccia_pagamento.dart';
import '../../features/partite/domain/gestione_partita_control.dart';
import '../../features/partite/domain/partita.dart';
import '../../features/partite/presentation/dashboard.dart';
import '../../features/partite/presentation/dettaglio_partita.dart';
import '../../features/partite/presentation/form_creazione_partita.dart';
import '../../features/strutture/domain/campo.dart';
import '../../features/strutture/presentation/dashboard_gestore.dart';
import '../../features/utenza/domain/account.dart';
import '../../features/utenza/domain/registrazione_control.dart';
import '../../features/utenza/presentation/form_onboarding.dart';
import '../../features/utenza/presentation/form_player_card.dart';
import '../../features/utenza/presentation/impostazioni_account.dart';
import '../../features/voto_notifiche/presentation/form_voto_mvp.dart';
import 'shell_navigazione_gestore.dart';
import 'shell_navigazione_principale.dart';
import '../provider/autenticazione_provider.dart';
import '../provider/gestione_transazioni_provider.dart';
import '../theme/tema_kickly.dart';

/// Espone lo stato minimo di autenticazione richiesto dal router.
///
/// E' un'interfaccia: chi la implementa avvisa i listener quando l'utente
/// entra o esce, e il router ricalcola il reindirizzamento (vedi
/// `refreshListenable` in [AppRouter]). Senza l'avviso, dopo il login l'app
/// resterebbe sulla schermata in cui si trova.
abstract interface class SessioneProvider implements Listenable {
  /// Indica se l'utente dispone di una sessione autenticata.
  bool get autenticato;
}

/// Sessione sempre non autenticata, usata finche' non esiste
/// AutenticazioneControl.
///
/// Non cambia mai stato, quindi non ha listener da avvisare. E' `const` per
/// poter essere il valore predefinito di KicklyApp.
class SessioneNonAutenticata implements SessioneProvider {
  /// Crea la sessione non autenticata.
  const SessioneNonAutenticata();

  @override
  bool get autenticato => false;

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}

/// Navigator radice usato dai flussi che devono coprire la shell principale.
final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

/// Configura le rotte e impedisce l'accesso alla dashboard senza sessione.
class AppRouter {
  /// Crea il router usando il provider di sessione fornito dall'app o dai test.
  ///
  /// Il router ascolta [sessioneProvider]: a ogni cambio di sessione rivaluta
  /// la rotta corrente (login -> dashboard, logout -> schermata iniziale).
  AppRouter({
    required SessioneProvider sessioneProvider,
    RegistrazioneControl? registrazioneControl,
  }) : router = GoRouter(
         navigatorKey: _rootNavigatorKey,
         initialLocation: '/',
         refreshListenable: sessioneProvider,
         redirect: (BuildContext context, GoRouterState state) {
           // Le impostazioni dell'account (logout, KCK-215) sono solo per chi
           // e' autenticato, come la dashboard.
           // Anche la sezione Leghe (KCK-249) richiede un Giocatore
           // autenticato (entry condition di UC_LEG_1).
           final bool nellaZonaAutenticata =
               state.matchedLocation == '/dashboard' ||
               state.matchedLocation == '/partite' ||
               state.matchedLocation == '/impostazioni-account' ||
               // Flussi secondari e dettaglio partita richiedono un Giocatore
               // autenticato anche quando sono mostrati fuori dalla shell.
               state.matchedLocation.startsWith('/partite/') ||
               state.matchedLocation.startsWith('/leghe') ||
               state.matchedLocation.startsWith('/pagamento/') ||
               // Dashboard del Gestore del Campo (NP_GES): solo per chi e'
               // autenticato; il ruolo si controlla piu' sotto.
               state.matchedLocation.startsWith('/gestore') ||
               // Link d'invito (KCK-312): per unirsi serve un Giocatore
               // autenticato; senza sessione si torna all'inizio.
               state.matchedLocation.startsWith('/lega/invito/');
           // Schermata iniziale e login non servono a chi e' gia' autenticato:
           // dopo il login (RF_ACC_3, UI_7 -> Dashboard) si va alla dashboard.
           // La registrazione e' esclusa perche' dopo di essa l'onboarding di
           // UC_ACC_1 continua (scelta del ruolo, Player Card).
           final bool nellIngressoPubblico =
               state.matchedLocation == '/' ||
               state.matchedLocation == '/login';
           final bool nelFlussoOnboarding =
               state.matchedLocation == '/onboarding' ||
               state.matchedLocation == '/player-card';
           if (!sessioneProvider.autenticato &&
               (nellaZonaAutenticata || nelFlussoOnboarding)) {
             return '/';
           }

           if (sessioneProvider.autenticato &&
               registrazioneControl != null &&
               (nellIngressoPubblico ||
                   state.matchedLocation == '/dashboard' ||
                   state.matchedLocation.startsWith('/gestore') ||
                   nelFlussoOnboarding)) {
             return _destinazioneOnboarding(
               state.matchedLocation,
               registrazioneControl,
             );
           }
           if (sessioneProvider.autenticato && nellIngressoPubblico) {
             return '/dashboard';
           }

           return null;
         },
         routes: [
           GoRoute(
             path: '/',
             builder: (BuildContext context, GoRouterState state) =>
                 const SchermataIniziale(),
           ),
           GoRoute(
             path: '/login',
             builder: (BuildContext context, GoRouterState state) =>
                 const FormLogin(),
           ),
           GoRoute(
             path: '/registrazione',
             builder: (BuildContext context, GoRouterState state) =>
                 FormRegistrazione(control: registrazioneControl),
           ),
           GoRoute(
             path: '/onboarding',
             builder: (BuildContext context, GoRouterState state) {
               final Map<String, Object?>? dati = _datiFlusso(state.extra);
               return FormOnboarding(
                 control: registrazioneControl,
                 accountId: dati?['accountId'] as String?,
                 nome: dati?['nome'] as String?,
                 cognome: dati?['cognome'] as String?,
                 eta: dati?['eta'] as int?,
                 ruoloConfermato: dati?['ruoloConfermato'] == true,
               );
             },
           ),
           GoRoute(
             path: '/player-card',
             builder: (BuildContext context, GoRouterState state) {
               final Map<String, Object?>? dati = _datiFlusso(state.extra);
               return FormPlayerCard(
                 control: registrazioneControl,
                 accountId: dati?['accountId'] as String?,
                 nome: dati?['nome'] as String?,
                 cognome: dati?['cognome'] as String?,
                 eta: dati?['eta'] as int?,
               );
             },
           ),
           // Shell delle quattro sezioni principali (KCK-364).
           StatefulShellRoute.indexedStack(
             builder: (
               BuildContext context,
               GoRouterState state,
               StatefulNavigationShell navigationShell,
             ) => ShellNavigazionePrincipale(navigationShell: navigationShell),
             branches: [
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/dashboard',
                     builder: (BuildContext context, GoRouterState state) =>
                         const Dashboard.home(),
                   ),
                 ],
               ),
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/partite',
                     builder: (BuildContext context, GoRouterState state) =>
                         const Dashboard.partite(),
                     routes: [
                       // Questi flussi usano il Navigator radice per coprire
                       // la shell e lasciare spazio al contenuto.
                       // Riepilogo UI_PAR_3: usa i dati verificati dal Control.
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: 'nuova/riepilogo',
                         builder: (BuildContext context, GoRouterState state) {
                           final dati = _datiRiepilogoPartita(state.extra);
                           if (dati == null) {
                             return _schermataErroreArgomenti(
                               'I dati del riepilogo non sono disponibili. '
                               'Torna al modulo e riprova.',
                             );
                           }
                           return DettaglioPartita(
                             gestionePartitaControl:
                                 dati.gestionePartitaControl,
                             dataOra: dati.dataOra,
                             campo: dati.campo,
                             tipologia: dati.tipologia,
                             numPartecipantiRichiesti:
                                 dati.numPartecipantiRichiesti,
                             privacy: dati.privacy,
                             giocatoreId: dati.giocatoreId,
                             tariffaOraria: dati.tariffaOraria,
                             quotaIndividuale: dati.quotaIndividuale,
                             legaId: dati.legaId,
                             nomeLega: dati.nomeLega,
                           );
                         },
                       ),
                       // Creazione UI_PAR_2: riceve Control, Campi e Lega
                       // preselezionata dal chiamante.
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: 'nuova',
                         builder: (BuildContext context, GoRouterState state) {
                           final dati = _datiNuovaPartita(state.extra);
                           if (dati == null) {
                             return _schermataErroreArgomenti(
                               'Per creare una partita servono il Control e '
                               'la lista dei campi. Torna indietro e riapri '
                               'il modulo.',
                             );
                           }
                           final String? giocatoreId =
                               ProviderScope.containerOf(context, listen: false)
                                   .read(autenticazioneControlProvider)
                                   .idAccountAutenticato;
                           return FormCreazionePartita(
                             gestionePartitaControl:
                                 dati.gestionePartitaControl,
                             campi: dati.campi,
                             giocatoreId: giocatoreId,
                             legaId: dati.legaId,
                             nomeLega: dati.nomeLega,
                           );
                         },
                       ),
                       // Voto MVP di una partita conclusa (KCK-319).
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: ':id/voto-mvp',
                         builder: (BuildContext context, GoRouterState state) =>
                             FormVotoMVP(
                               partitaId: state.pathParameters['id']!,
                             ),
                       ),
                     ],
                   ),
                 ],
               ),
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/leghe',
                     builder: (BuildContext context, GoRouterState state) =>
                         const VistaLeghe(),
                     routes: [
                       // La dashboard resta nella shell; creazione, adesione
                       // e modifica aprono invece sul Navigator radice.
                       // Le rotte statiche precedono `:id`.
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: 'nuova',
                         builder: (BuildContext context, GoRouterState state) =>
                             const FormLega(),
                       ),
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: 'unisciti',
                         builder: (BuildContext context, GoRouterState state) =>
                             const FormAdesioneLega(),
                       ),
                       GoRoute(
                         path: ':id',
                         builder: (BuildContext context, GoRouterState state) =>
                             DashboardLega(
                               idLega: state.pathParameters['id']!,
                               lega: state.extra is Lega
                                   ? state.extra! as Lega
                                   : null,
                             ),
                         routes: [
                           GoRoute(
                             parentNavigatorKey: _rootNavigatorKey,
                             path: 'modifica',
                             redirect:
                                 (BuildContext context, GoRouterState state) =>
                                     state.extra is Lega
                                     ? null
                                     : '/leghe/${state.pathParameters['id']}',
                             builder: (
                               BuildContext context,
                               GoRouterState state,
                             ) => FormLega(lega: state.extra! as Lega),
                           ),
                         ],
                       ),
                     ],
                   ),
                 ],
               ),
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/impostazioni-account',
                     builder: (BuildContext context, GoRouterState state) =>
                         const ImpostazioniAccount(),
                   ),
                 ],
               ),
             ],
           ),
           // Shell del Gestore del Campo (NP_GES, UI_GES_1..4). Il modulo del
           // campo usa il Navigator radice per coprire la barra inferiore.
           StatefulShellRoute.indexedStack(
             builder: (
               BuildContext context,
               GoRouterState state,
               StatefulNavigationShell navigationShell,
             ) => ShellNavigazioneGestore(navigationShell: navigationShell),
             branches: [
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/gestore',
                     builder: (BuildContext context, GoRouterState state) =>
                         const DashboardGestore.home(),
                   ),
                 ],
               ),
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/gestore/campi',
                     builder: (BuildContext context, GoRouterState state) =>
                         const DashboardGestore.campi(),
                     routes: [
                       // La rotta statica precede `:id`.
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: 'nuovo',
                         builder: (BuildContext context, GoRouterState state) =>
                             const DashboardGestore.campo(),
                       ),
                       GoRoute(
                         parentNavigatorKey: _rootNavigatorKey,
                         path: ':id',
                         redirect: (
                           BuildContext context,
                           GoRouterState state,
                         ) => state.extra is Campo ? null : '/gestore/campi',
                         builder: (BuildContext context, GoRouterState state) =>
                             DashboardGestore.campo(
                               campo: state.extra! as Campo,
                             ),
                       ),
                     ],
                   ),
                 ],
               ),
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/gestore/accrediti',
                     builder: (BuildContext context, GoRouterState state) =>
                         const DashboardGestore.accrediti(),
                   ),
                 ],
               ),
               StatefulShellBranch(
                 routes: [
                   GoRoute(
                     path: '/gestore/profilo',
                     builder: (BuildContext context, GoRouterState state) =>
                         const ImpostazioniAccount(),
                   ),
                 ],
               ),
             ],
           ),
           // Pagamento della quota (KCK-316, UC_PAG_1): il Control arriva dal
           // provider, i metadati opzionali dalla schermata chiamante.
           GoRoute(
             path: '/pagamento/:quotaId/:partitaId',
             builder: (BuildContext context, GoRouterState state) {
               final Map<String, Object?>? dati = _datiPagamento(state.extra);
               return InterfacciaPagamento(
                 control: ProviderScope.containerOf(
                   context,
                   listen: false,
                 ).read(gestioneTransazioniControlProvider),
                 quotaId: state.pathParameters['quotaId']!,
                 partitaId: state.pathParameters['partitaId']!,
                 titoloPartita: dati?['titoloPartita'] as String?,
                 nomeCampo: dati?['nomeCampo'] as String?,
                 costoCampo: dati?['costoCampo'] as double?,
                 numPartecipanti: dati?['numPartecipanti'] as int?,
               );
             },
           ),
           // Dettaglio RSVP UI_PAR_4: resta fuori dalla shell. Il builder
           // conserva i controlli su payload, ID e corrispondenza della partita.
           GoRoute(
             path: '/partite/:id',
             builder: (BuildContext context, GoRouterState state) {
               final dati = _datiDettaglioRsvp(state.extra);
               final String? partitaId = state.pathParameters['id'];
               if (dati == null ||
                   partitaId == null ||
                   partitaId.trim().isEmpty ||
                   partitaId != dati.partita.id) {
                 return _schermataErroreArgomenti(
                   'I dati del dettaglio partita non sono disponibili. '
                   'Torna alla partita e riprova.',
                   titolo: 'Dettaglio partita',
                 );
               }
               return DettaglioPartita.rsvp(
                 partita: dati.partita,
                 campo: dati.campo,
                 tariffaOraria: dati.tariffaOraria,
                 quotaIndividuale: dati.quotaIndividuale,
                 nomeLega: dati.nomeLega,
               );
             },
           ),
           // Adesione dal link d'invito (KCK-312): il link condiviso da
           // GestioneLegaControl e' `<indirizzoBaseInvito>#/lega/invito/
           // <codice>`; si ricostruisce e si passa intero al Control, che lo
           // valida (uniscitiConLink).
           GoRoute(
             path: '/lega/invito/:codice',
             builder: (BuildContext context, GoRouterState state) =>
                 FormAdesioneLega(
                   linkInvito: '$indirizzoBaseInvito#${state.uri}',
                   codiceDaLink: state.pathParameters['codice'],
                 ),
           ),
         ],
       );

  /// Router GoRouter pronto per essere collegato a MaterialApp.router.
  final GoRouter router;

  /// Legge dal payload di rotta i Control, i Campi e l'eventuale Lega.
  static ({
    GestionePartitaControl gestionePartitaControl,
    List<Campo> campi,
    String? legaId,
    String? nomeLega,
  })?
  _datiNuovaPartita(Object? extra) {
    if (extra is! Map) return null;
    final Object? controllo = extra['gestionePartitaControl'];
    final Object? campi = extra['campi'];
    final Object? legaId = extra['legaId'];
    final Object? nomeLega = extra['nomeLega'];
    if (controllo is! GestionePartitaControl ||
        campi is! List<Campo> ||
        (legaId != null && legaId is! String) ||
        (nomeLega != null && nomeLega is! String)) {
      return null;
    }
    final String? legaIdValidata = legaId is String ? legaId : null;
    final String? nomeLegaValidato = nomeLega is String ? nomeLega : null;
    return (
      gestionePartitaControl: controllo,
      campi: campi,
      legaId: legaIdValidata,
      nomeLega: nomeLegaValidato,
    );
  }

  /// Legge dal payload di rotta i dati e i costi approvati per il riepilogo.
  static ({
    GestionePartitaControl gestionePartitaControl,
    DateTime dataOra,
    Campo campo,
    String tipologia,
    int numPartecipantiRichiesti,
    String privacy,
    String giocatoreId,
    double tariffaOraria,
    double quotaIndividuale,
    String? legaId,
    String? nomeLega,
  })?
  _datiRiepilogoPartita(Object? extra) {
    if (extra is! Map) return null;
    final Object? controllo = extra['gestionePartitaControl'];
    final Object? dataOra = extra['dataOra'];
    final Object? campo = extra['campo'];
    final Object? tipologia = extra['tipologia'];
    final Object? numeroPartecipanti = extra['numPartecipantiRichiesti'];
    final Object? privacy = extra['privacy'];
    final Object? giocatoreId = extra['giocatoreId'];
    final Object? tariffaOraria = extra['tariffaOraria'];
    final Object? quotaIndividuale = extra['quotaIndividuale'];
    final Object? legaId = extra['legaId'];
    final Object? nomeLega = extra['nomeLega'];
    if (controllo is! GestionePartitaControl ||
        dataOra is! DateTime ||
        campo is! Campo ||
        tipologia is! String ||
        numeroPartecipanti is! int ||
        privacy is! String ||
        giocatoreId is! String ||
        tariffaOraria is! double ||
        quotaIndividuale is! double ||
        (legaId != null && legaId is! String) ||
        (nomeLega != null && nomeLega is! String)) {
      return null;
    }
    final String? legaIdValidata = legaId is String ? legaId : null;
    final String? nomeLegaValidato = nomeLega is String ? nomeLega : null;
    return (
      gestionePartitaControl: controllo,
      dataOra: dataOra,
      campo: campo,
      tipologia: tipologia,
      numPartecipantiRichiesti: numeroPartecipanti,
      privacy: privacy,
      giocatoreId: giocatoreId,
      tariffaOraria: tariffaOraria,
      quotaIndividuale: quotaIndividuale,
      legaId: legaIdValidata,
      nomeLega: nomeLegaValidato,
    );
  }

  /// Valida l'entity Partita e i metadati necessari al dettaglio RSVP.
  static ({
    Partita partita,
    Campo? campo,
    double? tariffaOraria,
    double? quotaIndividuale,
    String? nomeLega,
  })?
  _datiDettaglioRsvp(Object? extra) {
    if (extra is! Map) return null;
    final Object? partita = extra['partita'];
    final Object? campo = extra['campo'];
    final Object? tariffaOraria = extra['tariffaOraria'];
    final Object? quotaIndividuale = extra['quotaIndividuale'];
    final Object? nomeLega = extra['nomeLega'];
    if (partita is! Partita ||
        partita.id.trim().isEmpty ||
        partita.giocatoreId.trim().isEmpty ||
        partita.tipologia.trim().isEmpty ||
        partita.numPartecipantiRichiesti <= 0 ||
        !StatoPartita.valori.contains(partita.stato) ||
        // Partita senza Prenotazione (KCK-403): campo e importi assenti.
        (campo != null && (campo is! Campo || campo.id.trim().isEmpty)) ||
        (tariffaOraria != null &&
            (tariffaOraria is! double ||
                !tariffaOraria.isFinite ||
                tariffaOraria < 0)) ||
        (quotaIndividuale != null &&
            (quotaIndividuale is! double ||
                !quotaIndividuale.isFinite ||
                quotaIndividuale < 0)) ||
        (nomeLega != null && nomeLega is! String)) {
      return null;
    }
    final String? nomeLegaValidato = nomeLega is String ? nomeLega : null;
    return (
      partita: partita,
      campo: campo as Campo?,
      tariffaOraria: tariffaOraria as double?,
      quotaIndividuale: quotaIndividuale as double?,
      nomeLega: nomeLegaValidato,
    );
  }

  /// Spiega perché una rotta del flusso non può essere aperta senza payload.
  static Widget _schermataErroreArgomenti(
    String messaggio, {
    String titolo = 'Creazione partita',
  }) {
    return Scaffold(
      appBar: AppBar(title: Text(titolo)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            messaggio,
            textAlign: TextAlign.center,
            style: const TextStyle(color: ColoriKickly.testo),
          ),
        ),
      ),
    );
  }

  /// Verifica il payload necessario a riprendere i passi di onboarding.
  static Map<String, Object?>? _datiFlusso(Object? extra) {
    if (extra is! Map) {
      return null;
    }
    return {
      if (extra['accountId'] is String) 'accountId': extra['accountId'],
      if (extra['nome'] is String) 'nome': extra['nome'],
      if (extra['cognome'] is String) 'cognome': extra['cognome'],
      if (extra['eta'] is int) 'eta': extra['eta'],
      if (extra['ruoloConfermato'] is bool)
        'ruoloConfermato': extra['ruoloConfermato'],
    };
  }

  /// Accetta soltanto i metadati opzionali riconosciuti dalla schermata pagamenti.
  static Map<String, Object?>? _datiPagamento(Object? extra) {
    if (extra is! Map) {
      return null;
    }
    return {
      if (extra['titoloPartita'] is String)
        'titoloPartita': extra['titoloPartita'],
      if (extra['nomeCampo'] is String) 'nomeCampo': extra['nomeCampo'],
      if (extra['costoCampo'] is num)
        'costoCampo': (extra['costoCampo'] as num).toDouble(),
      if (extra['numPartecipanti'] is int)
        'numPartecipanti': extra['numPartecipanti'],
    };
  }

  /// Risolve il redirect asincrono in base al passo salvato nel Control.
  static Future<String?> _destinazioneOnboarding(
    String rottaCorrente,
    RegistrazioneControl control,
  ) async {
    final PassoOnboarding passo = await control.passoOnboardingDaRiprendere();
    final String destinazione = switch (passo) {
      PassoOnboarding.sceltaRuolo => '/onboarding',
      PassoOnboarding.playerCard => '/player-card',
      PassoOnboarding.nessuno => await _homeDelRuolo(control),
    };
    // Le schermate del Gestore sono tutte valide per un Gestore.
    if (destinazione == '/gestore' && rottaCorrente.startsWith('/gestore')) {
      return null;
    }
    return rottaCorrente == destinazione ? null : destinazione;
  }

  /// Home di chi ha finito l'onboarding: `/gestore` per il Gestore del
  /// Campo, `/dashboard` per il Giocatore. Se il ruolo non si legge si usa
  /// la dashboard del Giocatore, come prima dell'introduzione del Gestore.
  static Future<String> _homeDelRuolo(RegistrazioneControl control) async {
    try {
      final Account? account = await control.accountAutenticato();
      return account?.ruoloAccount == RuoloAccount.gestoreCampo
          ? '/gestore'
          : '/dashboard';
    } on Object {
      return '/dashboard';
    }
  }
}
