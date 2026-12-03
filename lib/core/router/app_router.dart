// Routing condiviso dell'app Kickly (infrastruttura, KCK-194).
//
// Il router decide quale schermata mostrare in base allo stato della sessione,
// letto da un'interfaccia SessioneProvider: cosi' non dipende da nessun SDK
// esterno (DG9 Portabilita' e modificabilita', SDD v1.4 §1.2) e nei test si
// usa una sessione finta. L'implementazione vera e' SessioneAutenticazione
// (lib/core/provider/autenticazione_provider.dart), sopra AutenticazioneControl.
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app.dart';
import '../../features/leghe/domain/gestione_lega_control.dart';
import '../../features/leghe/domain/lega.dart';
import '../../features/leghe/presentation/form_adesione_lega.dart';
import '../../features/leghe/presentation/form_lega.dart';
import '../../features/leghe/presentation/vista_leghe.dart';
import '../../features/pagamenti/domain/gestione_transazioni_control.dart';
import '../../features/pagamenti/presentation/interfaccia_pagamento.dart';
import '../../features/utenza/domain/registrazione_control.dart';
import '../../features/utenza/presentation/form_onboarding.dart';
import '../../features/utenza/presentation/form_player_card.dart';
import '../../features/utenza/presentation/impostazioni_account.dart';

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

/// Configura le rotte e impedisce l'accesso alla dashboard senza sessione.
class AppRouter {
  /// Crea il router usando il provider di sessione fornito dall'app o dai test.
  ///
  /// Il router ascolta [sessioneProvider]: a ogni cambio di sessione rivaluta
  /// la rotta corrente (login -> dashboard, logout -> schermata iniziale).
  AppRouter({
    required SessioneProvider sessioneProvider,
    GestioneTransazioniControl? gestioneTransazioniControl,
    RegistrazioneControl? registrazioneControl,
  }) : router = GoRouter(
         initialLocation: '/',
         refreshListenable: sessioneProvider,
         redirect: (BuildContext context, GoRouterState state) {
           // Le impostazioni dell'account (logout, KCK-215) sono solo per chi
           // e' autenticato, come la dashboard.
           // Anche la sezione Leghe (KCK-249) richiede un Giocatore
           // autenticato (entry condition di UC_LEG_1).
           final bool nellaZonaAutenticata =
               state.matchedLocation == '/dashboard' ||
               state.matchedLocation == '/impostazioni-account' ||
               state.matchedLocation.startsWith('/leghe') ||
               state.matchedLocation.startsWith('/pagamento/') ||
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
           GoRoute(
             path: '/impostazioni-account',
             builder: (BuildContext context, GoRouterState state) =>
                 const ImpostazioniAccount(),
           ),
           GoRoute(
             path: '/dashboard',
             builder: (BuildContext context, GoRouterState state) =>
                 const Dashboard(),
           ),
           if (gestioneTransazioniControl != null)
             GoRoute(
               path: '/pagamento/:quotaId/:partitaId',
               builder: (BuildContext context, GoRouterState state) {
                 final Map<String, Object?>? dati = _datiPagamento(state.extra);
                 return InterfacciaPagamento(
                   control: gestioneTransazioniControl,
                   quotaId: state.pathParameters['quotaId']!,
                   partitaId: state.pathParameters['partitaId']!,
                   titoloPartita: dati?['titoloPartita'] as String?,
                   nomeCampo: dati?['nomeCampo'] as String?,
                   costoCampo: dati?['costoCampo'] as double?,
                   numPartecipanti: dati?['numPartecipanti'] as int?,
                 );
               },
             ),
           // Sezione Leghe (KCK-249, NP_GIO_2): VistaLeghe -> FormLega ->
           // DashboardLega. `/leghe/nuova` sta prima di `/leghe/:id`, cosi'
           // "nuova" non e' letto come id di una lega.
           GoRoute(
             path: '/leghe',
             builder: (BuildContext context, GoRouterState state) =>
                 const VistaLeghe(),
           ),
           GoRoute(
             path: '/leghe/nuova',
             builder: (BuildContext context, GoRouterState state) =>
                 const FormLega(),
           ),
           // Adesione con codice (KCK-312, UI_LEG_4): come `/leghe/nuova`
           // sta prima di `/leghe/:id`.
           GoRoute(
             path: '/leghe/unisciti',
             builder: (BuildContext context, GoRouterState state) =>
                 const FormAdesioneLega(),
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
           GoRoute(
             path: '/leghe/:id',
             builder: (BuildContext context, GoRouterState state) =>
                 DashboardLega(
                   idLega: state.pathParameters['id']!,
                   lega: state.extra is Lega ? state.extra! as Lega : null,
                 ),
           ),
           // Modifica: la apre la DashboardLega (KCK-216) solo agli
           // amministratori (D13), passando la lega in `extra`. Senza la lega
           // non si puo' precompilare il modulo: si torna alla dashboard.
           GoRoute(
             path: '/leghe/:id/modifica',
             redirect: (BuildContext context, GoRouterState state) =>
                 state.extra is Lega
                 ? null
                 : '/leghe/${state.pathParameters['id']}',
             builder: (BuildContext context, GoRouterState state) =>
                 FormLega(lega: state.extra! as Lega),
           ),
         ],
       );

  /// Router GoRouter pronto per essere collegato a MaterialApp.router.
  final GoRouter router;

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
      PassoOnboarding.nessuno => '/dashboard',
    };
    return rottaCorrente == destinazione ? null : destinazione;
  }
}
