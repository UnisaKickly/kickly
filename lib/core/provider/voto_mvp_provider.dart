// Provider di VotoMVPControl (RF_POS_1).
//
// Collega i repository Supabase condivisi al Control, lasciando la GUI
// dipendente solo dal livello Domain.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/partite/data/supabase_partecipazione_repository.dart';
import '../../features/partite/data/supabase_partita_repository.dart';
import '../../features/voto_notifiche/data/supabase_votazione_mvp_repository.dart';
import '../../features/voto_notifiche/domain/voto_mvp_control.dart';
import '../persistence/supabase_client_provider.dart';

/// Rende disponibile il Control del voto MVP alle schermate e ai test.
final Provider<VotoMVPControl> votoMVPControlProvider =
    Provider<VotoMVPControl>((Ref ref) {
      final client = ref.watch(supabaseClientProvider);
      return VotoMVPControl(
        partitaRepository: SupabasePartitaRepository(client),
        partecipazioneRepository: SupabasePartecipazioneRepository(client),
        votazioneMVPRepository: SupabaseVotazioneMVPRepository(client),
      );
    });
