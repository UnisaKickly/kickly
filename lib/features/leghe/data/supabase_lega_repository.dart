import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/persistence/supabase_client_provider.dart';
import '../domain/gestione_adesione_control.dart';
import '../domain/lega.dart';
import '../domain/lega_repository.dart';

/// Implementazione Supabase del repository delle leghe.
///
/// Coordina le tabelle `lega`, `membro_lega` e `amministratore_lega` senza
/// generare dati di business per il codice invito.
class SupabaseLegaRepository implements LegaRepository {
  /// Crea un repository che usa il client Supabase condiviso.
  SupabaseLegaRepository(this._client);

  final SupabaseClient _client;

  /// Esegue una chiamata Supabase traducendo gli errori in AppException.
  Future<T> _execute<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } catch (error, stackTrace) {
      throw translateSupabaseError(error, stackTrace: stackTrace);
    }
  }

  /// Normalizza un nome come l'indice univoco della migration A.
  String _normalizeName(String name) => name.trim().toLowerCase();

  /// Estrae una Lega da una riga di relazione `lega(*)`.
  Lega _fromRelation(Map<String, dynamic> row) {
    final relation = row['lega'];
    if (relation is Map<String, dynamic>) {
      return Lega.fromJson(relation);
    }
    if (relation is List && relation.isNotEmpty && relation.first is Map) {
      return Lega.fromJson(Map<String, dynamic>.from(relation.first as Map));
    }
    return Lega.fromJson(row);
  }

  /// Restituisce l'errore per il tentativo di rimuovere l'unico amministratore.
  AppException _lastAdminError() {
    return AppException.database(
      message: 'Nomina un altro amministratore prima di uscire.',
      code: '23514',
    );
  }

  /// Verifica se un giocatore è già amministratore della lega.
  Future<bool> _isAdmin(String legaId, String giocatoreId) async {
    final row = await _client
        .from('amministratore_lega')
        .select('giocatore_id')
        .eq('lega_id', legaId)
        .eq('giocatore_id', giocatoreId)
        .maybeSingle();
    return row != null;
  }

  /// Conta gli amministratori della lega.
  Future<int> _adminCount(String legaId) async {
    final rows = await _client
        .from('amministratore_lega')
        .select('giocatore_id')
        .eq('lega_id', legaId);
    return rows.length;
  }

  @override
  Future<Lega> createLega(Lega lega, String adminGiocatoreId) {
    return _execute(() async {
      final response = await _client.rpc(
        'crea_lega',
        params: {
          'p_nome': lega.nome,
          'p_tipologia_match': lega.tipologiaMatch,
          'p_privacy': lega.privacy,
          'p_codice_invito': lega.codiceInvito,
          'p_scadenza_codice_invito': lega.scadenzaCodiceInvito
              ?.toUtc()
              .toIso8601String(),
          'p_admin_giocatore_id': adminGiocatoreId,
        },
      );
      if (response is Map<String, dynamic>) {
        return Lega.fromJson(response);
      }
      if (response is List &&
          response.isNotEmpty &&
          response.first is Map<String, dynamic>) {
        return Lega.fromJson(response.first as Map<String, dynamic>);
      }
      throw const FormatException('Risposta RPC crea_lega non valida');
    });
  }

  @override
  Future<Lega> updateLega(Lega lega) {
    return _execute(() async {
      final row = await _client
          .from('lega')
          .update(lega.toJson()..remove('id'))
          .eq('id', lega.id)
          .select()
          .single();
      return Lega.fromJson(row);
    });
  }

  @override
  Future<Lega?> findById(String id) {
    return _execute(() async {
      final row = await _client
          .from('lega')
          .select()
          .eq('id', id)
          .maybeSingle();
      return row == null ? null : Lega.fromJson(row);
    });
  }

  @override
  Future<Lega?> findByCodiceInvito(String codiceInvito) {
    return _execute(() async {
      final row = await _client
          .from('lega')
          .select()
          .eq('codice_invito', codiceInvito)
          .maybeSingle();
      return row == null ? null : Lega.fromJson(row);
    });
  }

  /// Aderisce alla lega tramite la RPC, che usa l'identità autenticata lato DB.
  ///
  /// Traduce gli errori specifici dell'invito nelle eccezioni di dominio,
  /// mantenendo la traduzione condivisa per gli altri errori PostgREST.
  @override
  Future<Lega> uniscitiConCodice(String codiceInvito, String giocatoreId) {
    return _execute(() async {
      try {
        final response = await _client.rpc(
          'unisciti_lega_con_codice',
          params: {'p_codice_invito': codiceInvito},
        );
        if (response is Map<String, dynamic>) {
          return Lega.fromJson(response);
        }
        if (response is List &&
            response.isNotEmpty &&
            response.first is Map<String, dynamic>) {
          return Lega.fromJson(response.first as Map<String, dynamic>);
        }
        throw const FormatException(
          'Risposta RPC unisciti_lega_con_codice non valida',
        );
      } on PostgrestException catch (error, stackTrace) {
        switch (error.code) {
          case 'KCK01':
            throw CodiceInvitoNonValidoException();
          case 'KCK02':
            throw CodiceInvitoScadutoException();
          case 'KCK03':
            throw GiocatoreGiaMembroException();
          case '28000':
            throw AppException.permission(
              originalError: error,
              stackTrace: stackTrace,
            );
          default:
            throw translateSupabaseError(error, stackTrace: stackTrace);
        }
      }
    });
  }

  @override
  Future<bool> existsByNome(String nome) {
    return _execute(() async {
      final escaped = nome
          .replaceAll(r'\', r'\\')
          .replaceAll('%', r'\%')
          .replaceAll('_', r'\_');
      final rows = await _client
          .from('lega')
          .select('nome')
          .ilike('nome', '%$escaped%');
      final normalized = _normalizeName(nome);
      return rows.any(
        (row) => _normalizeName(row['nome'] as String) == normalized,
      );
    });
  }

  @override
  Future<List<Lega>> findByGiocatore(String giocatoreId) {
    return _execute(() async {
      final rows = await _client
          .from('membro_lega')
          .select('lega(*)')
          .eq('giocatore_id', giocatoreId);
      return rows.map<Lega>(_fromRelation).toList();
    });
  }

  /// Legge gli id dei membri da `membro_lega`.
  ///
  /// La policy RLS `membro_lega_select_stessa_lega` restituisce le righe solo
  /// a chi e' membro della lega; per gli altri la lista e' vuota.
  @override
  Future<List<String>> findMembri(String legaId) {
    return _execute(() async {
      final rows = await _client
          .from('membro_lega')
          .select('giocatore_id')
          .eq('lega_id', legaId);
      return rows.map<String>((row) => row['giocatore_id'] as String).toList();
    });
  }

  /// Chiama la funzione SQL `membri_lega` (KCK-276).
  ///
  /// La funzione e' SECURITY DEFINER per leggere nome e cognome degli altri
  /// membri oltre la policy `account_select_own`, e restituisce righe solo a
  /// chi e' membro della lega.
  @override
  Future<List<MembroLega>> findMembriConRuolo(String legaId) {
    return _execute(() async {
      final rows = await _client.rpc(
        'membri_lega',
        params: {'p_lega_id': legaId},
      );
      return (rows as List<dynamic>).map<MembroLega>((dynamic riga) {
        final Map<String, dynamic> row = Map<String, dynamic>.from(riga as Map);
        return (
          idGiocatore: row['giocatore_id'] as String,
          nome: row['nome'] as String,
          cognome: row['cognome'] as String,
          amministratore: row['amministratore'] as bool,
        );
      }).toList();
    });
  }

  @override
  Future<List<Lega>> findPubbliche() {
    return _execute(() async {
      final rows = await _client
          .from('lega')
          .select()
          .eq('privacy', PrivacyLega.pubblica);
      return rows.map<Lega>(Lega.fromJson).toList();
    });
  }

  @override
  Future<void> aggiungiMembro(
    String legaId,
    String giocatoreId, {
    bool isAdmin = false,
  }) {
    return _execute(() async {
      // Il membro viene scritto prima dell'amministratore: al commit della
      // singola richiesta PostgREST ogni amministratore deve già essere membro.
      await _client.from('membro_lega').insert({
        'lega_id': legaId,
        'giocatore_id': giocatoreId,
      });
      if (isAdmin) {
        try {
          await _client.from('amministratore_lega').insert({
            'lega_id': legaId,
            'giocatore_id': giocatoreId,
          });
        } catch (error) {
          await _client
              .from('membro_lega')
              .delete()
              .eq('lega_id', legaId)
              .eq('giocatore_id', giocatoreId);
          rethrow;
        }
      }
    });
  }

  /// Cancella una riga di associazione e verifica che la DELETE l'abbia tolta.
  ///
  /// Con la RLS una DELETE non permessa non da' errore: tocca 0 righe
  /// (KCK-226). Si chiede quindi a PostgREST di restituire le righe
  /// cancellate e, se non ce ne sono, si lancia un errore di permesso
  /// (decisione dei PM). La RLS non distingue il permesso negato dalla riga
  /// gia' assente: anche questo secondo caso diventa un errore di permesso.
  Future<void> _cancellaAssociazione(
    String tabella,
    String legaId,
    String giocatoreId,
  ) async {
    final rows = await _client
        .from(tabella)
        .delete()
        .eq('lega_id', legaId)
        .eq('giocatore_id', giocatoreId)
        .select('giocatore_id');
    if (rows.isEmpty) {
      throw AppException.permission();
    }
  }

  /// Rimuove un membro dalla lega, togliendogli prima l'eventuale ruolo di
  /// amministratore.
  ///
  /// L'amministratore viene rimosso prima del membro: ogni constraint trigger
  /// DEFERRABLE INITIALLY DEFERRED vede uno stato valido al commit. Se il
  /// ruolo di amministratore non si puo' togliere ci si ferma subito, senza
  /// tentare la DELETE del membro.
  @override
  Future<void> rimuoviMembro(String legaId, String giocatoreId) {
    return _execute(() async {
      final eraAmministratore = await _isAdmin(legaId, giocatoreId);
      if (eraAmministratore && await _adminCount(legaId) <= 1) {
        throw _lastAdminError();
      }
      if (eraAmministratore) {
        await _cancellaAssociazione('amministratore_lega', legaId, giocatoreId);
      }
      await _cancellaAssociazione('membro_lega', legaId, giocatoreId);
    });
  }

  @override
  Future<void> promuoviAdAdmin(String legaId, String giocatoreId) {
    return _execute(() async {
      final member = await _client
          .from('membro_lega')
          .select('giocatore_id')
          .eq('lega_id', legaId)
          .eq('giocatore_id', giocatoreId)
          .maybeSingle();
      if (member == null) {
        throw AppException.database(
          message: 'Il giocatore deve essere membro della lega.',
          code: '23503',
        );
      }
      await _client.from('amministratore_lega').insert({
        'lega_id': legaId,
        'giocatore_id': giocatoreId,
      });
    });
  }

  @override
  Future<bool> isAmministratore(String legaId, String giocatoreId) {
    return _execute(() => _isAdmin(legaId, giocatoreId));
  }
}
