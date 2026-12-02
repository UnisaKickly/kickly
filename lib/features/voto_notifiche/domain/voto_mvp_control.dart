import '../../../core/errors/app_exception.dart';
import '../../partite/domain/partecipazione.dart';
import '../../partite/domain/partecipazione_repository.dart';
import '../../partite/domain/partita.dart';
import '../../partite/domain/partita_repository.dart';
import 'votazione_mvp.dart';
import 'votazione_mvp_repository.dart';

/// Coordina la consultazione dei partecipanti e la registrazione del voto MVP.
///
/// Le statistiche aggregate si ricavano dalle preferenze persistite e non
/// richiedono un aggiornamento separato tramite repository. La chiusura della
/// votazione e l'assegnazione del vincitore restano al flusso server: sebbene
/// l'interfaccia esponga i relativi metodi, l'implementazione Supabase li
/// riserva al server e il client autenticato riceve un errore RLS `42501`.
/// Questo Control, eseguito dal client, quindi non li invoca.
class VotoMVPControl {
  /// Crea il Control con i repository delle partite, partecipazioni e voti.
  VotoMVPControl({
    required this._partitaRepository,
    required this._partecipazioneRepository,
    required this._votazioneMVPRepository,
  });

  final PartitaRepository _partitaRepository;
  final PartecipazioneRepository _partecipazioneRepository;
  final VotazioneMVPRepository _votazioneMVPRepository;

  /// Restituisce i partecipanti confermati che il votante puo' scegliere.
  ///
  /// Richiede partita conclusa, votazione aperta e votante partecipante;
  /// esclude il votante dall'elenco per impedire l'autovoto (D14).
  Future<List<Partecipazione>> caricaGiocatoriVotabili(
    String partitaId,
    String votanteId,
  ) async {
    final partita = await _caricaPartita(partitaId);
    _richiediPartitaConclusa(partita);
    final votazione = await _caricaVotazione(partitaId);
    _richiediVotazioneAperta(votazione);
    final partecipazioni = await _partecipazioneRepository.findByPartita(
      partitaId,
    );
    _richiediPartecipanteConfermato(partecipazioni, votanteId);

    return partecipazioni
        .where(
          (partecipazione) =>
              partecipazione.rispostaStato == RispostaStato.confermata &&
              partecipazione.giocatoreId != votanteId,
        )
        .toList(growable: false);
  }

  /// Registra il voto del partecipante per un altro giocatore confermato.
  ///
  /// Il repository garantisce l'unicita' della preferenza; gli errori di rete
  /// vengono propagati senza trasformarli in un esito di successo.
  Future<void> votaMVP(
    String partitaId,
    String votanteId,
    String? giocatoreVotatoId,
  ) async {
    if (giocatoreVotatoId == null || giocatoreVotatoId.isEmpty) {
      throw AppException(
        message: 'Seleziona un giocatore da votare',
        code: 'giocatore_non_selezionato',
      );
    }

    final partita = await _caricaPartita(partitaId);
    _richiediPartitaConclusa(partita);
    final votazione = await _caricaVotazione(partitaId);
    _richiediVotazioneAperta(votazione);
    final partecipazioni = await _partecipazioneRepository.findByPartita(
      partitaId,
    );
    _richiediPartecipanteConfermato(partecipazioni, votanteId);

    final votoEsistente = await _votazioneMVPRepository.findPreferenzaVotato(
      votazione.id,
      votanteId,
    );
    if (votoEsistente != null) {
      throw AppException(
        message: 'Hai gia\' espresso il voto per questa partita',
        code: 'voto_gia_espresso',
      );
    }
    if (giocatoreVotatoId == votanteId) {
      throw AppException(
        message: 'Non e\' possibile votare se stessi',
        code: 'autovoto_non_ammesso',
      );
    }
    _richiediPartecipanteConfermato(partecipazioni, giocatoreVotatoId);

    await _votazioneMVPRepository.registraPreferenza(
      votazione.id,
      votanteId,
      giocatoreVotatoId,
    );
  }

  /// Legge i risultati correnti senza assegnare un vincitore o chiudere il voto.
  Future<Map<String, int>> caricaConteggioVoti(String partitaId) async {
    await _caricaPartita(partitaId);
    final votazione = await _caricaVotazione(partitaId);
    final partecipazioni = await _partecipazioneRepository.findByPartita(
      partitaId,
    );
    return _conteggiaVoti(votazione.id, partecipazioni);
  }

  /// Carica la partita o segnala che non esiste o non e' visibile.
  Future<Partita> _caricaPartita(String partitaId) async {
    final partita = await _partitaRepository.findById(partitaId);
    if (partita == null) {
      throw AppException(
        message: 'Partita non trovata',
        code: 'partita_non_trovata',
      );
    }
    return partita;
  }

  /// Carica l'unica votazione associata alla partita.
  Future<VotazioneMVP> _caricaVotazione(String partitaId) async {
    final votazione = await _votazioneMVPRepository.findByPartita(partitaId);
    if (votazione == null) {
      throw AppException(
        message: 'Votazione MVP non trovata',
        code: 'votazione_non_trovata',
      );
    }
    return votazione;
  }

  /// Rifiuta il voto finche' la partita non ha raggiunto lo stato Conclusa.
  void _richiediPartitaConclusa(Partita partita) {
    if (partita.stato != StatoPartita.conclusa) {
      throw AppException(
        message: 'La partita non e\' conclusa',
        code: 'partita_non_conclusa',
      );
    }
  }

  /// Rifiuta la votazione chiusa o oltre la sua scadenza registrata.
  void _richiediVotazioneAperta(VotazioneMVP votazione) {
    if (votazione.statoVotazione != StatoVotazione.aperta ||
        !DateTime.now().isBefore(votazione.scadenza)) {
      throw AppException(
        message: 'La votazione MVP e\' chiusa',
        code: 'votazione_chiusa',
      );
    }
  }

  /// Verifica che il giocatore abbia una partecipazione confermata.
  void _richiediPartecipanteConfermato(
    List<Partecipazione> partecipazioni,
    String giocatoreId,
  ) {
    final partecipante = partecipazioni.any(
      (partecipazione) =>
          partecipazione.giocatoreId == giocatoreId &&
          partecipazione.rispostaStato == RispostaStato.confermata,
    );
    if (!partecipante) {
      throw AppException(
        message: 'Il giocatore non ha partecipato alla partita',
        code: 'giocatore_non_partecipante',
      );
    }
  }

  /// Calcola i voti ricevuti dai partecipanti confermati interrogando le
  /// preferenze gia' persistite, senza introdurre uno spareggio o un vincitore.
  Future<Map<String, int>> _conteggiaVoti(
    String votazioneId,
    List<Partecipazione> partecipazioni,
  ) async {
    final partecipanti = partecipazioni
        .where(
          (partecipazione) =>
              partecipazione.rispostaStato == RispostaStato.confermata,
        )
        .map((partecipazione) => partecipazione.giocatoreId)
        .toSet();
    final conteggi = {for (final giocatoreId in partecipanti) giocatoreId: 0};

    final preferenze = await Future.wait(
      partecipanti.map(
        (votanteId) => _votazioneMVPRepository.findPreferenzaVotato(
          votazioneId,
          votanteId,
        ),
      ),
    );
    for (final preferenza in preferenze) {
      if (preferenza != null && conteggi.containsKey(preferenza)) {
        conteggi[preferenza] = conteggi[preferenza]! + 1;
      }
    }
    return Map.unmodifiable(conteggi);
  }
}
