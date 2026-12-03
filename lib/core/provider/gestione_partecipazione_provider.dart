// Provider di GestionePartecipazioneControl (RF_PAR_2).
//
// Collega i repository Supabase del livello Data al Control Domain, cosi' le
// Boundary usano il provider senza dipendere direttamente dai repository.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/partite/data/supabase_partecipazione_repository.dart';
import '../../features/partite/data/supabase_partita_repository.dart';
import '../../features/partite/domain/gestione_partecipazione_control.dart';
import '../persistence/supabase_client_provider.dart';

/// Control RSVP e consultazione dei partecipanti confermati (RF_PAR_2).
final Provider<GestionePartecipazioneControl>
gestionePartecipazioneControlProvider = Provider<GestionePartecipazioneControl>(
  (Ref ref) {
    final client = ref.watch(supabaseClientProvider);
    return GestionePartecipazioneControl(
      partecipazioneRepository: SupabasePartecipazioneRepository(client),
      partitaRepository: SupabasePartitaRepository(client),
    );
  },
);
