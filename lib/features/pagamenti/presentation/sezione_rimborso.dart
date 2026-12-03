import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/provider/gestione_transazioni_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../domain/quota.dart';

/// Mostra al Giocatore lo stato della propria quota dopo l'annullamento.
class SezioneRimborso extends ConsumerStatefulWidget {
  /// Crea la sezione collegata alla partita annullata.
  const SezioneRimborso({required this.partitaId, super.key});

  /// Identificativo della partita da cui leggere la quota del Giocatore.
  final String partitaId;

  @override
  /// Crea lo stato che carica e presenta lo stato della quota.
  ConsumerState<SezioneRimborso> createState() => _SezioneRimborsoState();
}

/// Gestisce la lettura della quota e il retry in caso di errore.
class _SezioneRimborsoState extends ConsumerState<SezioneRimborso> {
  late Future<Quota?> _quota;

  @override
  /// Avvia la lettura della quota quando la sezione viene mostrata.
  void initState() {
    super.initState();
    _quota = _leggiQuota();
  }

  /// Legge dal Control la quota del Giocatore autenticato, senza modificarla.
  Future<Quota?> _leggiQuota() {
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();
    if (idGiocatore == null) {
      return Future<Quota?>.value(null);
    }

    return ref
        .read(gestioneTransazioniControlProvider)
        .leggiQuotaGiocatore(
          partitaId: widget.partitaId,
          idGiocatore: idGiocatore,
        );
  }

  /// Ripete esclusivamente la lettura della quota richiesta dal Giocatore.
  void _riprova() {
    setState(() {
      _quota = _leggiQuota();
    });
  }

  /// Mostra caricamento, errore o stato della quota nella scheda della partita.
  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<Quota?>(
          future: _quota,
          builder: (context, snapshot) => _contenuto(snapshot),
        ),
      ),
    );
  }

  /// Traduce l'esito della lettura nel contenuto previsto per ogni stato.
  Widget _contenuto(AsyncSnapshot<Quota?> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const Center(
        child: CircularProgressIndicator(color: ColoriKickly.accento),
      );
    }

    if (snapshot.hasError) {
      final Object errore = snapshot.error!;
      final String messaggio = errore is AppException
          ? errore.message
          : AppException.unexpected().message;
      return _messaggioErrore(messaggio);
    }

    final Quota? quota = snapshot.data;
    if (quota == null) {
      return const Text(
        "Non c'è nessuna quota da rimborsare.",
        style: TextStyle(color: ColoriKickly.testo),
      );
    }

    final String? messaggio = switch (quota.statoVersamento) {
      StatoVersamento.daVersare => "Non c'è nessuna quota da rimborsare.",
      StatoVersamento.rimborsata =>
        'La tua quota di ${_formattaEuro(quota.importo)} è stata rimborsata.',
      StatoVersamento.versata =>
        'La tua quota di ${_formattaEuro(quota.importo)} non risulta ancora '
            'rimborsata.',
      _ => null,
    };
    if (messaggio == null) {
      return _messaggioErrore(AppException.unexpected().message);
    }
    return Text(messaggio, style: const TextStyle(color: ColoriKickly.testo));
  }

  /// Mostra l'errore della lettura e permette di ripeterla senza altre azioni.
  Widget _messaggioErrore(String messaggio) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(messaggio, style: const TextStyle(color: ColoriKickly.errore)),
        const SizedBox(height: 8),
        TextButton(onPressed: _riprova, child: const Text('Riprova')),
      ],
    );
  }

  /// Formatta l'importo con due decimali e la virgola usata nell'app.
  String _formattaEuro(double importo) {
    return '€ ${importo.toStringAsFixed(2).replaceAll('.', ',')}';
  }
}
