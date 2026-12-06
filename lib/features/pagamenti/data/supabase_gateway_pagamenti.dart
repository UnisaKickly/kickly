import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:kickly/core/errors/app_exception.dart';

import '../../../core/persistence/supabase_client_provider.dart';
import '../domain/gateway_pagamenti.dart';

/// Gateway Supabase che inoltra le richieste di accredito alla Edge Function.
///
/// La chiave Stripe e il calcolo del netto restano sul server, senza esporre
/// dettagli del fornitore allo strato Domain.
class SupabaseGatewayPagamenti implements GatewayPagamenti {
  /// Crea il gateway usando il client Supabase condiviso.
  SupabaseGatewayPagamenti(this._client);

  final SupabaseClient _client;

  /// Crea la Checkout per la quota e traduce gli errori stabili della funzione.
  @override
  Future<EsitoRichiestaPagamento> richiediPagamento(String quotaId) async {
    try {
      final response = await _client.functions.invoke(
        'pagamenti',
        body: {'azione': 'crea_pagamento', 'quota_id': quotaId},
      );
      final data = response.data;
      if (data is Map) {
        if (data['url'] is String && (data['url'] as String).isNotEmpty) {
          return EsitoRichiestaPagamento(
            stato: StatoRichiestaPagamento.avviato,
            checkoutUrl: data['url'] as String,
          );
        }
        final stato = data['esito'];
        if (stato is String && _esitiTerminaliPagamento.contains(stato)) {
          return EsitoRichiestaPagamento(stato: stato);
        }
      }
      throw AppException.unexpected(originalError: data);
    } on FunctionException catch (error, stackTrace) {
      final codice = _codiceErroreFunzione(error);
      if (codice != null) {
        throw AppException(
          message: 'La richiesta di pagamento non e\' stata completata.',
          code: codice,
          originalError: error,
          stackTrace: stackTrace,
        );
      }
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

  @override
  /// Chiede alla Edge Function `pagamenti` di accreditare la prenotazione.
  Future<void> disponiAccredito(String prenotazioneId) async {
    try {
      final response = await _client.functions.invoke(
        'pagamenti',
        body: {
          'azione': 'disponi_accredito',
          'prenotazione_id': prenotazioneId,
        },
      );
      final data = response.data;
      if (data is Map && data['esito'] == 'accredito_disposto') {
        return;
      }
      throw AppException.unexpected(originalError: data);
    } catch (error, stackTrace) {
      throw translateSupabaseError(error, stackTrace: stackTrace);
    }
  }

  @override
  /// Chiede alla Edge Function `pagamenti` di rimborsare le quote versate
  /// della partita annullata e traduce gli errori stabili della funzione,
  /// con lo stesso schema di [richiediPagamento].
  Future<EsitoRimborso> disponiRimborso(String partitaId) async {
    try {
      final response = await _client.functions.invoke(
        'pagamenti',
        body: {'azione': 'rimborsa_quote', 'partita_id': partitaId},
      );
      final data = response.data;
      if (data is Map &&
          data['esito'] == 'rimborso_disposto' &&
          data['quote_rimborsate'] is num &&
          data['totale'] is num) {
        return EsitoRimborso(
          quoteRimborsate: (data['quote_rimborsate'] as num).toInt(),
          totale: (data['totale'] as num).toDouble(),
        );
      }
      throw AppException.unexpected(originalError: data);
    } on FunctionException catch (error, stackTrace) {
      final codice = _codiceErroreFunzione(error);
      if (codice != null) {
        throw AppException(
          message: 'La richiesta di rimborso non e\' stata completata.',
          code: codice,
          originalError: error,
          stackTrace: stackTrace,
        );
      }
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

  @override
  /// Chiede alla Edge Function `pagamenti` (azione `onboarding_gestore`) di
  /// creare o riprendere l'account di pagamento del Gestore e restituisce
  /// l'URL della procedura guidata del fornitore.
  Future<String> avviaCollegamentoAccount() async {
    try {
      final response = await _client.functions.invoke(
        'pagamenti',
        body: {'azione': 'onboarding_gestore'},
      );
      final data = response.data;
      if (data is Map && data['url'] is String) {
        final String url = data['url'] as String;
        if (url.isNotEmpty) return url;
      }
      throw AppException.unexpected(originalError: data);
    } on FunctionException catch (error, stackTrace) {
      final codice = _codiceErroreFunzione(error);
      if (codice != null) {
        throw AppException(
          message: 'Il collegamento dell\'account non e\' stato completato.',
          code: codice,
          originalError: error,
          stackTrace: stackTrace,
        );
      }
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

  /// Estrae il codice applicativo stabile dal payload d'errore della funzione.
  String? _codiceErroreFunzione(FunctionException error) {
    final details = error.details;
    if (details is Map && details['codice'] is String) {
      return details['codice'] as String;
    }
    return null;
  }
}

const _esitiTerminaliPagamento = {
  StatoRichiestaPagamento.annullato,
  StatoRichiestaPagamento.rifiutato,
  StatoRichiestaPagamento.esitoNonPervenuto,
};
