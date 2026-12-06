// ignore_for_file: close_sinks

import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/partecipazione.dart';
import '../domain/partecipazione_repository.dart';
import '../domain/partita.dart';
import '../domain/partita_repository.dart';

/// Implementazione in memoria di PartecipazioneRepository.
///
/// Fornisce letture e osservazione del contratto pubblico e simula la Edge
/// Function `rsvp` (con la stessa logica di `gestisci_rsvp`) per i test dei
/// Control, senza accesso al database.
class InMemoryPartecipazioneRepository implements PartecipazioneRepository {
  /// Crea un repository vuoto con emissioni Realtime simulabili nei test.
  ///
  /// [partitaRepository] serve solo a [registraRisposta], che legge capienza
  /// e stato della partita e li aggiorna come farebbe il server.
  InMemoryPartecipazioneRepository({this.partitaRepository});

  /// Repository delle partite letto e aggiornato dalla simulazione RSVP.
  final PartitaRepository? partitaRepository;
  final Map<String, Partecipazione> _partecipazioni = {};
  final Map<String, StreamController<List<Partecipazione>>> _controllers = {};

  /// Coda delle richieste RSVP: le esegue una alla volta, come il lock
  /// `FOR UPDATE` sulla riga della partita in `gestisci_rsvp` (DG3).
  Future<void> _codaRsvp = Future<void>.value();

  /// Contatore per gli id fittizi delle partecipazioni create da un RSVP.
  int _prossimoId = 1;

  /// Giocatore autenticato simulato: sul server lo ricava la Edge Function
  /// dal token, qui lo imposta il test prima di chiamare [registraRisposta].
  @visibleForTesting
  String? giocatoreAutenticatoId;

  /// Aggiunge o sostituisce una partecipazione nella memoria del test.
  void _put(Partecipazione partecipazione) {
    _partecipazioni[partecipazione.id] = partecipazione;
  }

  /// Notifica un canale Realtime simulato con le partecipazioni della partita.
  void _emit(String partitaId) {
    final controller = _controllers[partitaId];
    if (controller == null || controller.isClosed) return;
    controller.add(
      _partecipazioni.values
          .where((partecipazione) => partecipazione.partitaId == partitaId)
          .toList(),
    );
  }

  @override
  /// Recupera la Partecipazione dalla memoria tramite la sua chiave.
  Future<Partecipazione?> findById(String id) async => _partecipazioni[id];

  @override
  /// Restituisce tutte le Partecipazioni della Partita indicata.
  Future<List<Partecipazione>> findByPartita(String partitaId) async {
    return _partecipazioni.values
        .where((partecipazione) => partecipazione.partitaId == partitaId)
        .toList();
  }

  @override
  /// Restituisce tutte le Partecipazioni del Giocatore indicato.
  Future<List<Partecipazione>> findByGiocatore(String giocatoreId) async {
    return _partecipazioni.values
        .where((partecipazione) => partecipazione.giocatoreId == giocatoreId)
        .toList();
  }

  @override
  /// Recupera la risposta univoca del Giocatore per la Partita indicata.
  Future<Partecipazione?> findByGiocatoreEPartita(
    String giocatoreId,
    String partitaId,
  ) async {
    for (final partecipazione in _partecipazioni.values) {
      if (partecipazione.giocatoreId == giocatoreId &&
          partecipazione.partitaId == partitaId) {
        return partecipazione;
      }
    }
    return null;
  }

  @override
  /// Osserva le Partecipazioni della Partita mediante un stream simulato.
  Stream<List<Partecipazione>> osservaPartecipazioni(String partitaId) {
    final existing = _controllers[partitaId];
    if (existing != null && !existing.isClosed) return existing.stream;

    late StreamController<List<Partecipazione>> controller;
    controller = StreamController<List<Partecipazione>>.broadcast(
      onListen: () {
        controller.add(
          _partecipazioni.values
              .where((partecipazione) => partecipazione.partitaId == partitaId)
              .toList(),
        );
      },
      onCancel: () {
        _controllers.remove(partitaId);
      },
    );
    _controllers[partitaId] = controller;
    return controller.stream;
  }

  /// Simula un evento Realtime per i soli test unitari.
  ///
  /// Il metodo ha una mutazione visibile solo ai test e non viene esposto
  /// dall'interfaccia PartecipazioneRepository, preservando il contratto DG3.
  @visibleForTesting
  void simulaAggiornamentoRealtime(
    String partitaId,
    List<Partecipazione> partecipazioni,
  ) {
    for (final partecipazione in _partecipazioni.values.toList()) {
      if (partecipazione.partitaId == partitaId) {
        _partecipazioni.remove(partecipazione.id);
      }
    }
    for (final partecipazione in partecipazioni) {
      _put(partecipazione);
    }
    _emit(partitaId);
  }

  @override
  /// Simula la Edge Function `rsvp` serializzando le richieste.
  ///
  /// Ogni richiesta attende la fine della precedente, poi applica la logica
  /// di `gestisci_rsvp`: cosi' due conferme simultanee sull'ultimo posto
  /// producono una sola conferma, come nel database.
  /// Il giocatore si legge al momento della chiamata, come il token della
  /// richiesta HTTP, non quando la richiesta esce dalla coda.
  Future<EsitoRsvp> registraRisposta(String partitaId, String risposta) {
    final giocatoreId = giocatoreAutenticatoId;
    final esito = _codaRsvp.then(
      (_) => _gestisciRsvp(partitaId, risposta, giocatoreId),
    );
    _codaRsvp = esito.then((_) {}, onError: (_) {});
    return esito;
  }

  /// Logica di `gestisci_rsvp` (migration 20261124144500) sui dati in memoria.
  Future<EsitoRsvp> _gestisciRsvp(
    String partitaId,
    String risposta,
    String? giocatoreId,
  ) async {
    final partitaRepository = this.partitaRepository;
    if (giocatoreId == null || partitaRepository == null) {
      throw StateError(
        'Configurare giocatoreAutenticatoId e partitaRepository',
      );
    }
    // Come gestisci_rsvp: valori diversi da conferma/ritiro sono rifiutati
    // prima di leggere o scrivere qualsiasi dato.
    if (risposta != 'conferma' && risposta != 'ritiro') {
      throw ArgumentError.value(risposta, 'risposta', 'RSVP non ammesso');
    }
    final partita = await partitaRepository.findById(partitaId);
    if (partita == null) return _creaEsito('partita_non_trovata');

    final esistente = await findByGiocatoreEPartita(giocatoreId, partitaId);
    final confermati = (await findByPartita(partitaId))
        .where((p) => p.rispostaStato == RispostaStato.confermata)
        .length;
    if (partita.stato != StatoPartita.aperta &&
        partita.stato != StatoPartita.completa) {
      return _creaEsito(
        'partita_non_aperta',
        postiRimasti: max(0, partita.numPartecipantiRichiesti - confermati),
        statoPartita: partita.stato,
      );
    }

    if (risposta == 'ritiro') {
      var rimasti = confermati;
      if (esistente != null &&
          esistente.rispostaStato == RispostaStato.confermata) {
        _put(_conRisposta(esistente, RispostaStato.ritirata));
        rimasti--;
      }
      if (partita.stato == StatoPartita.completa &&
          rimasti < partita.numPartecipantiRichiesti) {
        await partitaRepository.updateStato(partitaId, StatoPartita.aperta);
      }
      _emit(partitaId);
      return _creaEsito(
        'ritirata',
        postiRimasti: max(0, partita.numPartecipantiRichiesti - rimasti),
        statoPartita:
            partita.stato == StatoPartita.completa &&
                rimasti < partita.numPartecipantiRichiesti
            ? StatoPartita.aperta
            : partita.stato,
      );
    }

    if (esistente != null &&
        esistente.rispostaStato == RispostaStato.confermata) {
      return _creaEsito(
        'gia_confermata',
        postiRimasti: max(0, partita.numPartecipantiRichiesti - confermati),
        statoPartita: partita.stato,
      );
    }
    if (confermati >= partita.numPartecipantiRichiesti ||
        partita.stato == StatoPartita.completa) {
      return _creaEsito(
        'partita_al_completo',
        postiRimasti: 0,
        statoPartita: StatoPartita.completa,
      );
    }

    _put(
      esistente != null
          ? _conRisposta(esistente, RispostaStato.confermata)
          : Partecipazione(
              id: 'rsvp-${_prossimoId++}',
              giocatoreId: giocatoreId,
              partitaId: partitaId,
              rispostaStato: RispostaStato.confermata,
              dataRisposta: DateTime.now().toUtc(),
              golPartita: 0,
              assistPartita: 0,
            ),
    );
    final statoPartita = confermati + 1 >= partita.numPartecipantiRichiesti
        ? StatoPartita.completa
        : StatoPartita.aperta;
    if (statoPartita == StatoPartita.completa) {
      await partitaRepository.updateStato(partitaId, StatoPartita.completa);
    }
    _emit(partitaId);
    return _creaEsito(
      'confermata',
      postiRimasti: max(0, partita.numPartecipantiRichiesti - confermati - 1),
      statoPartita: statoPartita,
    );
  }

  /// Crea un esito RSVP con i valori calcolati dalla simulazione in memoria.
  EsitoRsvp _creaEsito(
    String esito, {
    int? postiRimasti,
    String? statoPartita,
  }) => (esito: esito, postiRimasti: postiRimasti, statoPartita: statoPartita);

  /// Copia una Partecipazione cambiando risposta e data della risposta.
  Partecipazione _conRisposta(Partecipazione p, String rispostaStato) {
    return Partecipazione(
      id: p.id,
      giocatoreId: p.giocatoreId,
      partitaId: p.partitaId,
      rispostaStato: rispostaStato,
      dataRisposta: DateTime.now().toUtc(),
      golPartita: p.golPartita,
      assistPartita: p.assistPartita,
    );
  }
}
