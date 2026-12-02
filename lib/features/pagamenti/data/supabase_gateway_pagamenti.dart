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
}
