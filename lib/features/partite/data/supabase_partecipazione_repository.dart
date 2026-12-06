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
  final Map<String, Set<SequenziatoreRefreshPartecipazioni>>
  _sequenziatoriAttivi = {};

  /// Invalida le letture avviate prima della risposta RSVP per la partita.
  void _invalidaRefreshInCorso(String partitaId) {
    final sequenziatori = _sequenziatoriAttivi[partitaId];
    if (sequenziatori == null) return;
    for (final sequenziatore in sequenziatori) {
      sequenziatore.invalida();
    }
  }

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
    final sequenziatore = SequenziatoreRefreshPartecipazioni();

    /// Aggiorna lo stream rileggendo lo stato persistito dopo un evento.
    Future<void> refresh() async {
      if (cancellato || controller.isClosed) return;
      final richiesta = sequenziatore.inizia();
      try {
        final partecipazioni = await findByPartita(partitaId);
        if (cancellato ||
            controller.isClosed ||
            !sequenziatore.eCorrente(richiesta)) {
          return;
        }
        controller.add(partecipazioni);
      } catch (error, stackTrace) {
        if (cancellato ||
            controller.isClosed ||
            !sequenziatore.eCorrente(richiesta)) {
          return;
        }
        controller.addError(
          translateSupabaseError(error, stackTrace: stackTrace),
        );
      }
    }

    controller = StreamController<List<Partecipazione>>.broadcast(
      onListen: () {
        (_sequenziatoriAttivi[partitaId] ??= {}).add(sequenziatore);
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
              if (status == RealtimeSubscribeStatus.subscribed) {
                unawaited(refresh());
                return;
              }
              if (status == RealtimeSubscribeStatus.channelError ||
                  status == RealtimeSubscribeStatus.timedOut) {
                controller.addError(
                  translateSupabaseError(
                    error ?? StateError('Realtime partecipazioni non attivo'),
                  ),
                );
              }
            });
      },
      onCancel: () async {
        // Impedisce a refresh e callback gia' accodati di emettere dopo la
        // cancellazione, anche se la chiusura del canale richiede del tempo.
        cancellato = true;
        sequenziatore.invalida();
        final sequenziatori = _sequenziatoriAttivi[partitaId];
        sequenziatori?.remove(sequenziatore);
        if (sequenziatori != null && sequenziatori.isEmpty) {
          _sequenziatoriAttivi.remove(partitaId);
        }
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
  /// trovata, al completo, non aperta): il `codice` diventa l'esito, con i
  /// posti e lo stato se presenti. Gli altri errori diventano AppException.
  Future<EsitoRsvp> registraRisposta(String partitaId, String risposta) async {
    try {
      final response = await _client.functions.invoke(
        'rsvp',
        body: {'partita_id': partitaId, 'risposta': risposta},
      );
      final data = response.data;
      if (data is Map && data['esito'] is String) {
        final esito = _decodificaEsito(data);
        if (_esitoPositivo(esito.esito)) {
          _invalidaRefreshInCorso(partitaId);
        }
        return esito;
      }
      throw AppException.unexpected(originalError: data);
    } on FunctionException catch (error, stackTrace) {
      final details = error.details;
      if ((error.status == 404 || error.status == 409) &&
          details is Map &&
          details['codice'] is String) {
        return _decodificaEsito({
          'esito': details['codice'],
          'posti_rimasti': details['posti_rimasti'],
          'stato_partita': details['stato_partita'],
        });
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

  /// Converte i campi JSON della Edge Function in un risultato tipizzato.
  EsitoRsvp _decodificaEsito(Map<dynamic, dynamic> data) {
    final esito = data['esito'];
    final Object? postiRimasti = data['posti_rimasti'];
    final Object? statoPartita = data['stato_partita'];
    if (esito is! String ||
        (postiRimasti != null && postiRimasti is! int) ||
        (statoPartita != null && statoPartita is! String)) {
      throw AppException.unexpected(originalError: data);
    }

    if (_esitoPositivo(esito) &&
        (postiRimasti == null || statoPartita == null)) {
      throw AppException.unexpected(originalError: data);
    }

    return (
      esito: esito,
      postiRimasti: postiRimasti as int?,
      statoPartita: statoPartita as String?,
    );
  }

  /// Riconosce gli esiti RSVP che confermano lo stato corrente del server.
  bool _esitoPositivo(String esito) =>
      esito == 'confermata' || esito == 'ritirata' || esito == 'gia_confermata';
}

/// Sequenzia i refresh e invalida quelli iniziati prima di un RSVP completato.
class SequenziatoreRefreshPartecipazioni {
  int _sequenza = 0;

  /// Avvia una richiesta e restituisce il token usato per validarne l'esito.
  int inizia() => ++_sequenza;

  /// Dice se il risultato appartiene ancora all'ultima richiesta valida.
  bool eCorrente(int richiesta) => richiesta == _sequenza;

  /// Invalida le richieste pendenti prima di un cambio di stato autorevole.
  void invalida() {
    _sequenza++;
  }
}
