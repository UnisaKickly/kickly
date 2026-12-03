// Control GestionePartecipazioneControl della tabella degli oggetti del RAD
// (§3.4.4.1.3): realizza RF_PAR_2 e lo scenario SC_PAR_2, cioe' conferma e
// ritiro della presenza (RSVP) con il contatore dei posti in tempo reale.
//
// Ordine delle chiamate (non c'e' un sequence diagram per RF_PAR_2):
// DettaglioPartita -> confermaPresenza / ritiraPresenza
//   -> PartecipazioneRepository.registraRisposta -> Edge Function `rsvp`
//   -> funzione SQL `gestisci_rsvp`;
// DettaglioPartita -> osservaPostiDisponibili
//   -> PartitaRepository.findById + PartecipazioneRepository.osservaPartecipazioni.
//
// Il Control non decide se c'e' posto: lo decide solo il server, che serializza
// le richieste sulla partita (DG3, RNF_A_2). Qui si traducono gli esiti in
// eccezioni con il messaggio per l'utente.
import 'dart:math';

import '../../../core/errors/app_exception.dart';
import 'partecipazione.dart';
import 'partecipazione_repository.dart';
import 'partita_repository.dart';

/// Conferma rifiutata perche' la partita non ha piu' posti liberi.
///
/// Esito di TF_PAR_06 e TF_PAR_07: la risposta non e' registrata e il
/// Giocatore vede "Partita al completo" (DECISIONI_RAD D8).
class PartitaAlCompletoException extends AppException {
  /// Crea l'errore con il messaggio stabilito da D8.
  PartitaAlCompletoException()
    : super(message: 'Partita al completo', code: 'partita_al_completo');
}

/// RSVP rifiutato perche' la partita non e' "Aperta" ne' "Completa".
///
/// Riguarda le partite Annullate, Confermate o Concluse: lo statechart non
/// prevede conferma o ritiro in quegli stati.
class PartitaNonApertaException extends AppException {
  /// Crea l'errore leggibile per una partita che non accetta risposte.
  PartitaNonApertaException()
    : super(
        message: 'La partita non accetta piu\' risposte',
        code: 'partita_non_aperta',
      );
}

/// RSVP o lettura dei posti per una partita che non esiste.
class PartitaNonTrovataException extends AppException {
  /// Crea l'errore leggibile per una partita inesistente o non visibile.
  PartitaNonTrovataException()
    : super(message: 'Partita non trovata', code: 'partita_non_trovata');
}

/// Coordina l'RSVP del Giocatore e il contatore dei posti disponibili.
class GestionePartecipazioneControl {
  /// Crea il Control con i repository delle partecipazioni e delle partite.
  GestionePartecipazioneControl({
    required this.partecipazioneRepository,
    required this.partitaRepository,
  });

  /// Invia le risposte alla Edge Function e osserva le partecipazioni.
  final PartecipazioneRepository partecipazioneRepository;

  /// Fornisce il numero di partecipanti richiesti della partita.
  final PartitaRepository partitaRepository;

  /// Conferma la presenza del Giocatore autenticato alla partita.
  ///
  /// Se la presenza era gia' confermata non succede nulla (TF_PAR_08): la
  /// Partecipazione e' univoca e il server non ne crea una seconda.
  Future<void> confermaPresenza(String partitaId) {
    return _inviaRisposta(partitaId, 'conferma');
  }

  /// Ritira la presenza del Giocatore autenticato e libera il suo posto.
  ///
  /// Se la partita era "Completa" il server la riporta ad "Aperta" (TF_PAR_09).
  Future<void> ritiraPresenza(String partitaId) {
    return _inviaRisposta(partitaId, 'ritiro');
  }

  /// Verifica se il Giocatore ha una partecipazione confermata alla partita.
  ///
  /// La Boundary usa il risultato per mostrare azioni riservate ai partecipanti,
  /// senza accedere direttamente al repository.
  Future<bool> haPartecipazioneConfermata(
    String partitaId,
    String giocatoreId,
  ) async {
    final partecipazione = await partecipazioneRepository
        .findByGiocatoreEPartita(giocatoreId, partitaId);
    return partecipazione?.rispostaStato == RispostaStato.confermata;
  }

  /// Osserva in tempo reale i posti ancora disponibili della partita.
  ///
  /// A ogni aggiornamento delle partecipazioni emette
  /// `numPartecipantiRichiesti - confermate`, mai sotto 0. Il numero richiesto
  /// si legge una volta: non cambia mentre la partita accetta RSVP.
  Stream<int> osservaPostiDisponibili(String partitaId) async* {
    final partita = await partitaRepository.findById(partitaId);
    if (partita == null) {
      throw PartitaNonTrovataException();
    }
    await for (final partecipazioni
        in partecipazioneRepository.osservaPartecipazioni(partitaId)) {
      final confermate = partecipazioni
          .where((p) => p.rispostaStato == RispostaStato.confermata)
          .length;
      yield max(0, partita.numPartecipantiRichiesti - confermate);
    }
  }

  /// Invia la risposta al server e trasforma gli esiti di rifiuto in eccezioni.
  ///
  /// Gli errori tecnici (rete, permessi) arrivano gia' come AppException dal
  /// repository e passano invariati alla GUI.
  Future<void> _inviaRisposta(String partitaId, String risposta) async {
    final esito = await partecipazioneRepository.registraRisposta(
      partitaId,
      risposta,
    );
    switch (esito) {
      case 'confermata' || 'ritirata' || 'gia_confermata':
        return;
      case 'partita_al_completo':
        throw PartitaAlCompletoException();
      case 'partita_non_aperta':
        throw PartitaNonApertaException();
      case 'partita_non_trovata':
        throw PartitaNonTrovataException();
      default:
        throw AppException.unexpected(originalError: esito);
    }
  }
}
