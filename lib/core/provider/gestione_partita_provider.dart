// Provider di GestionePartitaControl e di GestioneCampiControl (KCK-340,
// autorizzati dai PM su KCK-340). Il secondo serve alla GUI per elencare i
// campi da passare a FormCreazionePartita (KCK-314).
//
// Collega gli strati come gestione_lega_provider.dart: crea i repository
// Supabase (strato Data) e i Control da cui GestionePartitaControl dipende
// (PrenotazioneControl, GestioneCampiControl, GestioneTransazioniControl) e
// lo mette a disposizione di GestioneLegaControl, che ne usa le
// consultazioni per la DashboardLega (RF_LEG_4, component.puml: LegheControl
// ..> PartiteControl). Nei test si sostituisce con `overrideWithValue(...)`.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/partite/data/supabase_partecipazione_repository.dart';
import '../../features/partite/data/supabase_partita_repository.dart';
import '../../features/partite/data/supabase_prenotazione_repository.dart';
import '../../features/partite/domain/gestione_partita_control.dart';
import '../../features/partite/domain/prenotazione_control.dart';
import '../../features/strutture/data/supabase_campo_repository.dart';
import '../../features/strutture/domain/gestione_campi_control.dart';
import '../persistence/supabase_client_provider.dart';
import 'gestione_transazioni_provider.dart';

/// Control dei campi: elenco per la scelta del campo e dati di tariffa e
/// disponibilita' (RF_PAR_1, decisione dei PM su KCK-340).
final Provider<GestioneCampiControl> gestioneCampiControlProvider =
    Provider<GestioneCampiControl>((Ref ref) {
      return GestioneCampiControl(
        campoRepository: SupabaseCampoRepository(
          ref.watch(supabaseClientProvider),
        ),
      );
    });

/// Control di creazione, annullamento e consultazione delle partite
/// (RF_PAR_1, RF_PAR_3, RF_LEG_4, D4).
final Provider<GestionePartitaControl> gestionePartitaControlProvider =
    Provider<GestionePartitaControl>((Ref ref) {
      final client = ref.watch(supabaseClientProvider);
      final gestioneCampiControl = ref.watch(gestioneCampiControlProvider);
      return GestionePartitaControl(
        prenotazioneControl: PrenotazioneControl(
          prenotazioneRepository: SupabasePrenotazioneRepository(client),
          gestioneCampiControl: gestioneCampiControl,
        ),
        gestioneCampiControl: gestioneCampiControl,
        partitaRepository: SupabasePartitaRepository(client),
        gestioneTransazioniControl: ref.watch(
          gestioneTransazioniControlProvider,
        ),
        // Letture della dashboard partite (D4, KCK-367).
        partecipazioneRepository: SupabasePartecipazioneRepository(client),
        prenotazioneRepository: SupabasePrenotazioneRepository(client),
      );
    });
