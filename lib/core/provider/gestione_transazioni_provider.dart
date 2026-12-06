// Provider di GestioneTransazioniControl (KCK-316, RF_PAG_1).
//
// Collega gli strati come gli altri provider di questa cartella: crea i
// repository Supabase e il gateway di pagamento (strato Data) e li passa al
// Control, cosi' InterfacciaPagamento dipende solo dal livello Domain.
// Nei test si sostituisce con `overrideWithValue(...)`.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/pagamenti/data/supabase_gateway_pagamenti.dart';
import '../../features/pagamenti/data/supabase_quota_repository.dart';
import '../../features/pagamenti/data/supabase_transazione_repository.dart';
import '../../features/pagamenti/domain/gestione_transazioni_control.dart';
import '../persistence/supabase_client_provider.dart';

/// Control di pagamento, versamento e rimborso delle quote (RF_PAG_1,
/// RF_PAG_3).
final Provider<GestioneTransazioniControl> gestioneTransazioniControlProvider =
    Provider<GestioneTransazioniControl>((Ref ref) {
      final client = ref.watch(supabaseClientProvider);
      return GestioneTransazioniControl(
        transazioneRepository: SupabaseTransazioneRepository(client),
        quotaRepository: SupabaseQuotaRepository(client),
        gatewayPagamenti: SupabaseGatewayPagamenti(client),
      );
    });
