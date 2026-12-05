import 'dart:async';
import 'dart:developer' as developer;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/persistence/supabase_client_provider.dart';
import '../domain/partecipazione.dart';
import '../domain/partecipazione_repository.dart';

/// Implementazione Supabase di PartecipazioneRepository.
///
/// Mantiene un canale Realtime per partita e aggiorna la lista con una nuova
/// lettura REST dopo ogni evento. L'RSVP non scrive la tabella: invoca la
/// Edge Function `rsvp`, che decide in modo atomico (DG3).
class SupabasePartecipazioneRepository implements PartecipazioneRepository {
  /// Crea il repository usando il client Supabase condiviso.
  SupabasePartecipazioneRepository(this._client);

  final SupabaseClient _client;

  /// Esegue una lettura Supabase traducendo gli errori in AppException.
  Future<T> _execute<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (error, stackTrace) {
      throw translateSupabaseError(error, stackTrace: stackTrace);
    }
  }

  @override
  /// Recupera la Partecipazione corrispondente alla chiave indicata.
  Future<Partecipazione?> findById(String id) {
    return _execute(() async {
      final row = await _client
          .from('partecipazione')
          .select()
          .eq('id', id)
          .maybeSingle();
      return row == null ? null : Partecipazione.fromJson(row);
    });
  }

  @override
  /// Restituisce tutte le Partecipazioni della Partita indicata.
  Future<List<Partecipazione>> findByPartita(String partitaId) {
    return _execute(() async {
      final rows = await _client
          .from('partecipazione')
          .select()
          .eq('partita_id', partitaId);
      return rows.map<Partecipazione>(Partecipazione.fromJson).toList();
    });
  }

  @override
  /// Restituisce tutte le Partecipazioni del Giocatore indicato.
  Future<List<Partecipazione>> findByGiocatore(String giocatoreId) {
    return _execute(() async {
      final rows = await _client
          .from('partecipazione')
          .select()
          .eq('giocatore_id', giocatoreId);
      return rows.map<Partecipazione>(Partecipazione.fromJson).toList();
    });
  }

  @override
  /// Recupera la risposta univoca del Giocatore per la Partita indicata.
  Future<Partecipazione?> findByGiocatoreEPartita(
    String giocatoreId,
    String partitaId,
  ) {
    return _execute(() async {
      final row = await _client
          .from('partecipazione')
          .select()
          .eq('giocatore_id', giocatoreId)
          .eq('partita_id', partitaId)
          .maybeSingle();
      return row == null ? null : Partecipazione.fromJson(row);
    });
  }

  @override
  /// Osserva le variazioni delle Partecipazioni e ricarica lo stato dopo ogni evento.
  Stream<List<Partecipazione>> osservaPartecipazioni(String partitaId) {
    // ignore: close_sinks
    late StreamController<List<Partecipazione>> controller;
    RealtimeChannel? channel;
    var cancellato = false;

    /// Aggiorna lo stream rileggendo lo stato persistito dopo un evento.
    Future<void> refresh() async {
      if (cancellato || controller.isClosed) return;
      try {
        final partecipazioni = await findByPartita(partitaId);
        if (cancellato || controller.isClosed) return;
        controller.add(partecipazioni);
      } catch (error, stackTrace) {
        if (cancellato || controller.isClosed) return;
        controller.addError(
          translateSupabaseError(error, stackTrace: stackTrace),
        );
      }
    }

    controller = StreamController<List<Partecipazione>>.broadcast(
      onListen: () {
        channel = _client
            .channel('partecipazione:$partitaId')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'partecipazione',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'partita_id',
                value: partitaId,
              ),
              callback: (_) {
                if (cancellato || controller.isClosed) return;
                unawaited(refresh());
              },
            )
            .subscribe((status, [error]) {
              if (cancellato || controller.isClosed) return;
              if (status == RealtimeSubscribeStatus.channelError ||
                  status == RealtimeSubscribeStatus.timedOut) {
                controller.addError(
                  translateSupabaseError(
                    error ?? StateError('Realtime partecipazioni non attivo'),
                  ),
                );
              }
            });
        unawaited(refresh());
      },
      onCancel: () async {
        // Impedisce a refresh e callback gia' accodati di emettere dopo la
        // cancellazione, anche se la chiusura del canale richiede del tempo.
        cancellato = true;
        final activeChannel = channel;
        channel = null;
        try {
          if (activeChannel != null) {
            final status = await _client.removeChannel(activeChannel);
            if (status != 'ok') {
              developer.log(
                'Chiusura del canale Realtime partecipazioni non riuscita.',
                name: 'SupabasePartecipazioneRepository',
                error: status,
              );
            }
          }
        } catch (error, stackTrace) {
          // La teardown non deve propagare errori asincroni al widget che
          // ha gia' cancellato la sottoscrizione.
          developer.log(
            'Errore durante la chiusura del canale Realtime partecipazioni.',
            name: 'SupabasePartecipazioneRepository',
            error: error,
            stackTrace: stackTrace,
          );
        } finally {
          // Non si attende close(): dentro onCancel il suo future dipende
          // da onCancel stesso e bloccherebbe lo smontaggio della schermata.
          if (!controller.isClosed) {
            unawaited(controller.close());
          }
        }
      },
    );
    return controller.stream;
  }

  @override
  /// Invoca la Edge Function `rsvp` e restituisce l'esito del server.
  ///
  /// Le risposte 404 e 409 della funzione sono esiti applicativi (partita non
  /// trovata, al completo, non aperta): se ne restituisce il `codice`, cosi'
  /// il Control decide il messaggio. Gli altri errori diventano AppException.
  Future<String> registraRisposta(String partitaId, String risposta) async {
    try {
      final response = await _client.functions.invoke(
        'rsvp',
        body: {'partita_id': partitaId, 'risposta': risposta},
      );
      final data = response.data;
      if (data is Map && data['esito'] is String) {
        return data['esito'] as String;
      }
      throw AppException.unexpected(originalError: data);
    } on FunctionException catch (error, stackTrace) {
      final details = error.details;
      if ((error.status == 404 || error.status == 409) &&
          details is Map &&
          details['codice'] is String) {
        return details['codice'] as String;
      }
      // 401: token assente o scaduto, come i rifiuti Auth degli altri metodi.
      if (error.status == 401) {
        throw AppException.permission(
          originalError: error,
          stackTrace: stackTrace,
        );
      }
      throw translateSupabaseError(error, stackTrace: stackTrace);
    } catch (error, stackTrace) {
      throw translateSupabaseError(error, stackTrace: stackTrace);
    }
  }
}
