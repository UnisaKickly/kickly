// Provider di GestioneLegaControl e dell'id del Giocatore autenticato
// (KCK-249).
//
// Collegano gli strati come autenticazione_provider.dart: creano il
// repository Supabase delle leghe (strato Data), lo passano al Control
// (strato Domain) e lo mettono a disposizione di FormLega e VistaLeghe. Nei
// test si sostituiscono con `overrideWithValue(...)`.
// KCK-312 aggiunge il provider di GestioneAdesioneControl per FormAdesioneLega
// (fuori ambito del ticket, approvato da simona).
// KCK-340 inietta GestionePartitaControl in GestioneLegaControl per la
// DashboardLega (RF_LEG_4), con l'autorizzazione dei PM.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/leghe/data/supabase_lega_repository.dart';
import '../../features/leghe/domain/gestione_adesione_control.dart';
import '../../features/leghe/domain/gestione_lega_control.dart';
import '../persistence/supabase_client_provider.dart';
import 'autenticazione_provider.dart';
import 'gestione_partita_provider.dart';

/// Control di creazione, modifica, elenco, membri e dashboard delle leghe
/// (RF_LEG_1, RF_LEG_3, RF_LEG_4).
final Provider<GestioneLegaControl> gestioneLegaControlProvider =
    Provider<GestioneLegaControl>((Ref ref) {
      return GestioneLegaControl(
        legaRepository: SupabaseLegaRepository(
          ref.watch(supabaseClientProvider),
        ),
        gestionePartitaControl: ref.watch(gestionePartitaControlProvider),
      );
    });

/// Control dell'adesione a una lega con codice o link d'invito (RF_LEG_2).
///
/// Usa lo stesso repository Supabase delle leghe: l'adesione passa dalla RPC
/// `unisciti_lega_con_codice`, che legge l'identita' autenticata lato DB.
final Provider<GestioneAdesioneControl> gestioneAdesioneControlProvider =
    Provider<GestioneAdesioneControl>((Ref ref) {
      return GestioneAdesioneControl(
        legaRepository: SupabaseLegaRepository(
          ref.watch(supabaseClientProvider),
        ),
      );
    });

/// Id del Giocatore con la sessione aperta, null se nessuno ha fatto
/// l'accesso.
///
/// Le Boundary delle leghe lo passano a GestioneLegaControl, che non dipende
/// da Gestione Utenza (component diagram dell'SDD). Lo legge da
/// AutenticazioneControl a ogni richiesta, cosi' segue login e logout.
final Provider<String? Function()> idGiocatoreAutenticatoProvider =
    Provider<String? Function()>((Ref ref) {
      final control = ref.watch(autenticazioneControlProvider);
      return () => control.idAccountAutenticato;
    });
