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
import 'dart:async';
import 'dart:developer' as developer;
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
  Future<EsitoRsvp> confermaPresenza(String partitaId) {
    return _inviaRisposta(partitaId, 'conferma');
  }

  /// Ritira la presenza del Giocatore autenticato e libera il suo posto.
  ///
  /// Se la partita era "Completa" il server la riporta ad "Aperta" (TF_PAR_09).
  Future<EsitoRsvp> ritiraPresenza(String partitaId) {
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
  /// si legge una volta: non cambia mentre la partita accetta RSVP. La
  /// cancellazione interrompe le letture pendenti e impedisce errori tardivi
  /// su uno stream che non ha piu' listener.
  Stream<int> osservaPostiDisponibili(String partitaId) {
    // Il Control gestisce la sottoscrizione interna per interromperla insieme
    // alla schermata che ascolta i posti disponibili.
    late StreamController<int> controller;
    StreamSubscription<List<Partecipazione>>? sottoscrizione;
    bool cancellato = false;

    /// Avvia le letture solo se il listener e' ancora attivo.
    Future<void> avviaOsservazione() async {
      try {
        final partita = await partitaRepository.findById(partitaId);
        if (cancellato || controller.isClosed) return;
        if (partita == null) {
          controller.addError(PartitaNonTrovataException(), StackTrace.current);
          await controller.close();
          return;
        }

        final streamPartecipazioni = partecipazioneRepository
            .osservaPartecipazioni(partitaId);
        if (cancellato || controller.isClosed) return;
        sottoscrizione = streamPartecipazioni.listen(
          (partecipazioni) {
            if (cancellato || controller.isClosed) return;
            try {
              final confermate = partecipazioni
                  .where((p) => p.rispostaStato == RispostaStato.confermata)
                  .length;
              controller.add(
                max(0, partita.numPartecipantiRichiesti - confermate),
              );
            } catch (errore, stackTrace) {
              if (!cancellato && !controller.isClosed) {
                controller.addError(errore, stackTrace);
              }
            }
          },
          onError: (Object errore, StackTrace stackTrace) {
            if (cancellato || controller.isClosed) return;
            controller.addError(errore, stackTrace);
          },
          onDone: () {
            if (!cancellato && !controller.isClosed) {
              unawaited(controller.close());
            }
          },
        );
      } catch (errore, stackTrace) {
        if (cancellato || controller.isClosed) return;
        controller.addError(errore, stackTrace);
        await controller.close();
      }
    }

    controller = StreamController<int>(
      onListen: () => unawaited(avviaOsservazione()),
      onCancel: () async {
        // Impedisce emissioni tardive prima di attendere la cancellazione
        // della lettura Realtime sottostante.
        cancellato = true;
        try {
          await sottoscrizione?.cancel();
        } catch (errore, stackTrace) {
          // La chiusura non deve propagare errori asincroni dopo lo smontaggio.
          developer.log(
            "Errore durante la cancellazione dell'osservazione RSVP.",
            name: 'GestionePartecipazioneControl',
            error: errore,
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

  /// Invia la risposta al server e trasforma gli esiti di rifiuto in eccezioni.
  ///
  /// Gli errori tecnici (rete, permessi) arrivano gia' come AppException dal
  /// repository e passano invariati alla GUI.
  Future<EsitoRsvp> _inviaRisposta(String partitaId, String risposta) async {
    final esito = await partecipazioneRepository.registraRisposta(
      partitaId,
      risposta,
    );
    switch (esito.esito) {
      case 'confermata' || 'ritirata':
        if (esito.postiRimasti == null || esito.statoPartita == null) {
          throw AppException.unexpected(originalError: esito);
        }
        return esito;
      case 'gia_confermata':
        throw AppException(
          message: 'Hai già confermato la tua presenza a questa partita.',
          code: 'gia_confermata',
        );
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
