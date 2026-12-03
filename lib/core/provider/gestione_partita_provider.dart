// Provider di GestionePartitaControl (KCK-340, autorizzato dai PM nel
// commento su KCK-340).
//
// Collega gli strati come gestione_lega_provider.dart: crea i repository
// Supabase (strato Data) e i Control da cui GestionePartitaControl dipende
// (PrenotazioneControl, GestioneCampiControl, GestioneTransazioniControl) e
// lo mette a disposizione di GestioneLegaControl, che ne usa le
// consultazioni per la DashboardLega (RF_LEG_4, component.puml: LegheControl
// ..> PartiteControl). Nei test si sostituisce con `overrideWithValue(...)`.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pagamenti/data/supabase_gateway_pagamenti.dart';
import '../../features/pagamenti/data/supabase_quota_repository.dart';
import '../../features/pagamenti/data/supabase_transazione_repository.dart';
import '../../features/pagamenti/domain/gestione_transazioni_control.dart';
import '../../features/partite/data/supabase_partita_repository.dart';
import '../../features/partite/data/supabase_prenotazione_repository.dart';
import '../../features/partite/domain/gestione_partita_control.dart';
import '../../features/partite/domain/prenotazione_control.dart';
import '../../features/strutture/data/supabase_campo_repository.dart';
import '../../features/strutture/domain/gestione_campi_control.dart';
import '../persistence/supabase_client_provider.dart';

/// Control di creazione, annullamento e consultazione delle partite
/// (RF_PAR_1, RF_PAR_3, RF_LEG_4).
final Provider<GestionePartitaControl> gestionePartitaControlProvider =
    Provider<GestionePartitaControl>((Ref ref) {
      final client = ref.watch(supabaseClientProvider);
      final gestioneCampiControl = GestioneCampiControl(
        campoRepository: SupabaseCampoRepository(client),
      );
      return GestionePartitaControl(
        prenotazioneControl: PrenotazioneControl(
          prenotazioneRepository: SupabasePrenotazioneRepository(client),
          gestioneCampiControl: gestioneCampiControl,
        ),
        gestioneCampiControl: gestioneCampiControl,
        partitaRepository: SupabasePartitaRepository(client),
        gestioneTransazioniControl: GestioneTransazioniControl(
          transazioneRepository: SupabaseTransazioneRepository(client),
          quotaRepository: SupabaseQuotaRepository(client),
          gatewayPagamenti: SupabaseGatewayPagamenti(client),
        ),
      );
    });
