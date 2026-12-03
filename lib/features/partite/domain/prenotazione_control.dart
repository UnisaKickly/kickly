// Control PrenotazioneControl della tabella degli oggetti del RAD (UC_PAR_1):
// verifica la disponibilita' del Campo e prenota lo slot della partita.
//
// Ordine delle chiamate (SD_UC_PAR_1): GestionePartitaControl.richiediRiepilogo
// -> verificaSlot -> GestioneCampiControl.getDisponibilita (D26) ->
// PrenotazioneRepository.findSlotOccupati (decisione B di KCK-313).
// GestionePartitaControl.finalizzaCreazione -> prenotaSlot ->
// PrenotazioneRepository.creaPartitaConSlot: una sola operazione atomica (RPC
// `crea_partita`) che sostituisce i due passi "create Partita" e
// "prenotaSlot -> create Prenotazione" del sequence (decisione C di KCK-313).
//
// Orari: la fascia del campo e l'orario chiesto si confrontano sull'ora
// LOCALE; intervalli e chiamate al repository sono in UTC (decisione G).
import '../../../core/errors/app_exception.dart';
import '../../strutture/domain/gestione_campi_control.dart';
import 'partita.dart';
import 'prenotazione.dart';
import 'prenotazione_repository.dart';

/// Slot non disponibile sul campo scelto (UC_PAR_1 A1, scelta DC2 del Test
/// Plan): occupato, fuori dagli orari del campo o campo non disponibile.
///
/// [slotAlternativi] contiene fino a 3 orari di inizio liberi della stessa
/// giornata sullo stesso campo, i piu' vicini all'orario chiesto, in ora
/// locale; puo' essere vuota.
class SlotNonDisponibileException extends AppException {
  /// Crea l'errore con gli slot alternativi da proporre all'utente.
  SlotNonDisponibileException(List<DateTime> slotAlternativi)
    : slotAlternativi = List.unmodifiable(slotAlternativi),
      super(
        message:
            "Lo slot scelto non e' disponibile. Scegli un altro orario o un "
            'altro campo.',
        code: 'slot_non_disponibile',
      );

  /// Orari di inizio alternativi liberi, in ora locale (al massimo 3).
  final List<DateTime> slotAlternativi;
}

/// Il server non e' raggiungibile mentre si finalizza la creazione (UC_PAR_1
/// E1): la partita non e' registrata e lo slot non e' bloccato.
class CreazionePartitaNonRiuscitaException extends AppException {
  /// Crea l'errore conservando l'eccezione di rete originale.
  CreazionePartitaNonRiuscitaException({super.originalError, super.stackTrace})
    : super(
        message: 'Impossibile contattare il server. Riprova.',
        code: 'creazione_partita_non_riuscita',
      );
}

/// Verifica e prenota gli slot dei campi per le partite.
class PrenotazioneControl {
  /// Crea il Control con il repository delle prenotazioni e il Control dei
  /// campi, da cui legge gli orari di disponibilita' (D26).
  ///
  /// [orologio] restituisce l'ora attuale (serve a scartare gli slot
  /// alternativi troppo vicini); nei test si sostituisce.
  PrenotazioneControl({
    required this.prenotazioneRepository,
    required this.gestioneCampiControl,
    DateTime Function()? orologio,
  }) : _orologio = orologio ?? DateTime.now;

  /// Durata di uno slot prenotato. E' l'unico punto in cui e' definita: la
  /// usano anche il calcolo della quota e l'intervallo della Prenotazione
  /// (decisione D di KCK-313).
  static const durataSlot = Duration(hours: 1);

  /// Anticipo minimo tra la creazione e l'inizio della partita (decisione E
  /// di KCK-313). Sta qui e non in GestionePartitaControl perche' lo usano
  /// entrambi i Control: la validazione e il filtro degli slot alternativi.
  static const anticipoMinimo = Duration(hours: 3);

  /// Passo tra gli slot alternativi proposti quando lo slot chiesto non e'
  /// disponibile (UC_PAR_1 A1; passo approvato dai PM, D30).
  static const passoAlternative = Duration(minutes: 30);

  /// Numero massimo di slot alternativi proposti (decisione G).
  static const numMassimoAlternative = 3;

  /// Codice PostgreSQL del vincolo di esclusione sugli slot sovrapposti
  /// (D24), con cui creaPartitaConSlot segnala uno slot gia' preso.
  static const _codiceSlotOccupato = '23P01';

  /// Persiste partita e prenotazione e legge gli slot occupati.
  final PrenotazioneRepository prenotazioneRepository;

  /// Fornisce gli orari di disponibilita' del Campo (D26).
  final GestioneCampiControl gestioneCampiControl;

  final DateTime Function() _orologio;

  /// Sigle dei giorni ammesse in `Campo.orariDisponibilita`, nell'ordine di
  /// `DateTime.weekday` (lun = 1 ... dom = 7).
  static const _giorni = ['lun', 'mar', 'mer', 'gio', 'ven', 'sab', 'dom'];

  /// Formato "giorno-giorno HH:MM-HH:MM" con una sola fascia (decisione G),
  /// es. "lun-dom 09:00-23:00". Le ore vanno da 00 a 23: "24:00" non e'
  /// ammesso.
  static final _formatoOrari = RegExp(
    r'^(lun|mar|mer|gio|ven|sab|dom)-(lun|mar|mer|gio|ven|sab|dom) '
    r'([01]\d|2[0-3]):([0-5]\d)-([01]\d|2[0-3]):([0-5]\d)$',
  );

  /// Verifica che lo slot di [durataSlot] che inizia a [inizio] sia
  /// disponibile sul campo [campoId] (UC_PAR_1 passo 2).
  ///
  /// Controlla 1) che lo slot stia negli orari di disponibilita' del campo e
  /// 2) che non si sovrapponga a uno slot occupato. Se non e' disponibile
  /// lancia [SlotNonDisponibileException] con gli slot alternativi (A1).
  /// Campo inesistente o orari non interpretabili: slot non disponibile,
  /// senza alternative e senza leggere gli slot occupati.
  Future<void> verificaSlot(String campoId, DateTime inizio) async {
    final locale = inizio.toLocal();
    final orari = await gestioneCampiControl.getDisponibilita(campoId);
    final fascia = orari == null ? null : _interpretaOrariDisponibilita(orari);
    if (fascia == null || !fascia.giorni.contains(locale.weekday)) {
      throw SlotNonDisponibileException(const []);
    }

    final occupati = await _slotOccupatiDelGiorno(campoId, locale);
    if (_slotNellaFascia(fascia, locale) && !_sovrapposto(locale, occupati)) {
      return;
    }
    throw SlotNonDisponibileException(
      _slotAlternativi(fascia, locale, occupati),
    );
  }

  /// Orari di inizio liberi del campo [campoId] nel giorno [giorno] (ora
  /// locale), dal piu' presto al piu' tardi, a passi di [passoAlternative].
  ///
  /// Serve a FormCreazionePartita per mostrare subito quali orari si possono
  /// scegliere (RAD: la form "mostra disponibilita'"), invece di scoprire lo
  /// slot occupato solo dopo l'invio (UC_PAR_1 passo 2 resta la verifica
  /// definitiva, [verificaSlot]). Usa gli stessi criteri di [verificaSlot] e
  /// degli slot alternativi: dentro gli orari del campo, non sovrapposti a
  /// slot occupati, non prima di adesso + [anticipoMinimo]. Campo
  /// inesistente, orari non interpretabili o campo chiuso quel giorno:
  /// lista vuota. Gli errori del repository arrivano alla GUI.
  Future<List<DateTime>> slotLiberi(String campoId, DateTime giorno) async {
    final locale = giorno.toLocal();
    final orari = await gestioneCampiControl.getDisponibilita(campoId);
    final fascia = orari == null ? null : _interpretaOrariDisponibilita(orari);
    if (fascia == null || !fascia.giorni.contains(locale.weekday)) {
      return const [];
    }
    final occupati = await _slotOccupatiDelGiorno(campoId, locale);
    return _orariLiberiDelGiorno(fascia, locale, occupati);
  }

  /// Registra la [partita] e blocca il suo slot sul campo [campoId] con una
  /// sola operazione atomica (UC_PAR_1 passo 5, decisione C).
  ///
  /// La Prenotazione parte `bloccato` con l'intervallo in UTC; id, importi e
  /// scadenza del blocco sono segnaposto: li assegnano il database e il
  /// trigger `calcola_importi_e_scadenza_prenotazione` (D25), e tornano nel
  /// record restituito. Errori:
  /// - slot preso nel frattempo ('23P01') -> [SlotNonDisponibileException]
  ///   con le alternative (vuote se non si riescono a calcolare);
  /// - rete -> [CreazionePartitaNonRiuscitaException] (E1);
  /// - ogni altro errore si rilancia invariato.
  Future<({Partita partita, Prenotazione prenotazione})> prenotaSlot(
    Partita partita,
    String campoId,
  ) async {
    final inizio = partita.dataOra;
    final prenotazione = Prenotazione(
      id: '',
      partitaId: partita.id,
      campoId: campoId,
      intervallo: _intervallo(inizio),
      statoBlocco: StatoBlocco.bloccato,
      costoConcordato: 0,
      quotaIndividuale: 0,
      commissione: 0,
      nettoGestore: 0,
    );

    try {
      return await prenotazioneRepository.creaPartitaConSlot(
        partita,
        prenotazione,
      );
    } on AppException catch (errore, stackTrace) {
      if (errore.code == _codiceSlotOccupato) {
        throw SlotNonDisponibileException(
          await _alternativeDopoConflitto(campoId, inizio.toLocal()),
        );
      }
      if (errore.code == 'network') {
        throw CreazionePartitaNonRiuscitaException(
          originalError: errore,
          stackTrace: stackTrace,
        );
      }
      rethrow;
    }
  }

  /// Libera lo slot prenotato dalla partita [partitaId] (RF_PAR_3, D6): la
  /// Prenotazione passa a `liberato` e la scadenza del blocco si azzera
  /// (D24), cosi' il campo torna prenotabile da altri.
  ///
  /// La chiama GestionePartitaControl.gestisciAnnullamento DOPO aver portato
  /// la partita ad Annullata: la policy RLS su `prenotazione` permette
  /// all'organizzatore di liberare lo slot solo di una partita gia'
  /// Annullata. Se la partita non ha una Prenotazione (o e' gia' liberata)
  /// non c'e' niente da liberare. Gli errori del repository si propagano.
  Future<void> liberaSlot(String partitaId) async {
    final prenotazione = await prenotazioneRepository.findByPartita(partitaId);
    if (prenotazione == null ||
        prenotazione.statoBlocco == StatoBlocco.liberato) {
      return;
    }
    await prenotazioneRepository.updateStatoBlocco(
      prenotazione.id,
      StatoBlocco.liberato,
      null,
    );
  }

  /// Alternative da proporre quando creaPartitaConSlot trova lo slot gia'
  /// preso. Se rileggere orari o slot occupati fallisce con un errore del
  /// repository ([AppException]), la lista e' vuota: all'utente basta sapere
  /// che lo slot non e' piu' libero. Gli errori di programmazione non si
  /// nascondono e si propagano.
  Future<List<DateTime>> _alternativeDopoConflitto(
    String campoId,
    DateTime locale,
  ) async {
    try {
      final orari = await gestioneCampiControl.getDisponibilita(campoId);
      final fascia = orari == null
          ? null
          : _interpretaOrariDisponibilita(orari);
      if (fascia == null || !fascia.giorni.contains(locale.weekday)) {
        return const [];
      }
      final occupati = await _slotOccupatiDelGiorno(campoId, locale);
      return _slotAlternativi(fascia, locale, occupati);
    } on AppException {
      return const [];
    }
  }

  /// Legge con una sola chiamata gli slot occupati della giornata locale di
  /// [locale]; i limiti si passano al repository in UTC.
  Future<List<({DateTime inizio, DateTime fine})>> _slotOccupatiDelGiorno(
    String campoId,
    DateTime locale,
  ) async {
    final inizioGiorno = DateTime(locale.year, locale.month, locale.day);
    final fineGiorno = DateTime(locale.year, locale.month, locale.day + 1);
    final intervalli = await prenotazioneRepository.findSlotOccupati(
      campoId,
      inizioGiorno.toUtc(),
      fineGiorno.toUtc(),
    );
    return [for (final intervallo in intervalli) ?_leggiIntervallo(intervallo)];
  }

  /// Fino a [numMassimoAlternative] orari di inizio liberi nella fascia del
  /// giorno di [chiesto], a passi di [passoAlternative] dall'apertura fino a
  /// chiusura - [durataSlot].
  ///
  /// Si scartano gli slot sovrapposti a quelli occupati e quelli che
  /// iniziano prima di adesso + [anticipoMinimo]. Ordine: i piu' vicini
  /// all'orario chiesto; a parita' di distanza, il piu' presto.
  List<DateTime> _slotAlternativi(
    ({Set<int> giorni, int apertura, int chiusura}) fascia,
    DateTime chiesto,
    List<({DateTime inizio, DateTime fine})> occupati,
  ) {
    final liberi = _orariLiberiDelGiorno(fascia, chiesto, occupati);
    liberi.sort((a, b) {
      final distanza = a
          .difference(chiesto)
          .abs()
          .compareTo(b.difference(chiesto).abs());
      return distanza != 0 ? distanza : a.compareTo(b);
    });
    return liberi.take(numMassimoAlternative).toList();
  }

  /// Tutti gli orari di inizio liberi del giorno di [giorno], in ordine
  /// cronologico: a passi di [passoAlternative] dall'apertura fino a chiusura
  /// - [durataSlot], scartando gli slot sovrapposti a quelli [occupati] e
  /// quelli che iniziano prima di adesso + [anticipoMinimo]. Lo usano sia
  /// [slotLiberi] sia gli slot alternativi, cosi' i criteri sono gli stessi.
  List<DateTime> _orariLiberiDelGiorno(
    ({Set<int> giorni, int apertura, int chiusura}) fascia,
    DateTime giorno,
    List<({DateTime inizio, DateTime fine})> occupati,
  ) {
    final primoAmmesso = _orologio().add(anticipoMinimo);
    return [
      for (
        var minuti = fascia.apertura;
        minuti + durataSlot.inMinutes <= fascia.chiusura;
        minuti += passoAlternative.inMinutes
      )
        if (!DateTime(
              giorno.year,
              giorno.month,
              giorno.day,
              0,
              minuti,
            ).isBefore(primoAmmesso) &&
            !_sovrapposto(
              DateTime(giorno.year, giorno.month, giorno.day, 0, minuti),
              occupati,
            ))
          DateTime(giorno.year, giorno.month, giorno.day, 0, minuti),
    ];
  }

  /// Vero se lo slot che inizia a [inizio] si sovrappone a uno degli slot
  /// [occupati]. Intervalli semiaperti, come nel vincolo del database (D24):
  /// 19:00-20:00 e 20:00-21:00 non si sovrappongono.
  static bool _sovrapposto(
    DateTime inizio,
    List<({DateTime inizio, DateTime fine})> occupati,
  ) {
    final fine = inizio.add(durataSlot);
    return occupati.any(
      (slot) => inizio.isBefore(slot.fine) && slot.inizio.isBefore(fine),
    );
  }

  /// Interpreta `Campo.orariDisponibilita`.
  ///
  /// Restituisce i giorni (valori di `DateTime.weekday`) e la fascia in
  /// minuti dalla mezzanotte, oppure null se il testo non e' nel formato della
  /// decisione G. Non sono validi il giro di settimana (es. "ven-lun"),
  /// "24:00", piu' fasce e una fascia che non finisce dopo l'inizio. Un campo
  /// con orari non interpretabili si tratta come non disponibile.
  static ({Set<int> giorni, int apertura, int chiusura})?
  _interpretaOrariDisponibilita(String orariDisponibilita) {
    final match = _formatoOrari.firstMatch(orariDisponibilita.trim());
    if (match == null) return null;

    final primoGiorno = _giorni.indexOf(match.group(1)!) + 1;
    final ultimoGiorno = _giorni.indexOf(match.group(2)!) + 1;
    final apertura =
        int.parse(match.group(3)!) * 60 + int.parse(match.group(4)!);
    final chiusura =
        int.parse(match.group(5)!) * 60 + int.parse(match.group(6)!);
    if (primoGiorno > ultimoGiorno || apertura >= chiusura) return null;

    return (
      giorni: {for (var g = primoGiorno; g <= ultimoGiorno; g++) g},
      apertura: apertura,
      chiusura: chiusura,
    );
  }

  /// Vero se lo slot che inizia a [locale] (ora locale) e dura [durataSlot]
  /// sta tutto dentro la [fascia], nel giorno e nell'orario (decisione G).
  /// Poiche' la chiusura e' al massimo 23:59, uno slot che passa la
  /// mezzanotte non e' mai dentro la fascia.
  static bool _slotNellaFascia(
    ({Set<int> giorni, int apertura, int chiusura}) fascia,
    DateTime locale,
  ) {
    final inizioMinuti = locale.hour * 60 + locale.minute;
    final fineMinuti = inizioMinuti + durataSlot.inMinutes;
    return fascia.giorni.contains(locale.weekday) &&
        inizioMinuti >= fascia.apertura &&
        fineMinuti <= fascia.chiusura;
  }

  /// `Prenotazione.intervallo` dello slot che inizia a [inizio], in UTC nel
  /// formato 'AAAA-MM-GGTHH:MM/AAAA-MM-GGTHH:MM' (regola 4 di
  /// class_diagram_sdd.md, regex del trigger del database).
  static String _intervallo(DateTime inizio) {
    final utc = inizio.toUtc();
    return '${_formattaUtc(utc)}/${_formattaUtc(utc.add(durataSlot))}';
  }

  /// Scrive un istante UTC come 'AAAA-MM-GGTHH:MM'.
  static String _formattaUtc(DateTime utc) {
    String due(int n) => n.toString().padLeft(2, '0');
    return '${utc.year.toString().padLeft(4, '0')}-${due(utc.month)}-'
        '${due(utc.day)}T${due(utc.hour)}:${due(utc.minute)}';
  }

  /// Legge un intervallo UTC restituito da findSlotOccupati; null se il testo
  /// non e' nel formato atteso (lo slot si ignora: il vincolo di esclusione
  /// del database resta comunque la garanzia contro le sovrapposizioni).
  static ({DateTime inizio, DateTime fine})? _leggiIntervallo(String testo) {
    final parti = testo.split('/');
    if (parti.length != 2) return null;
    final inizio = DateTime.tryParse('${parti[0]}Z');
    final fine = DateTime.tryParse('${parti[1]}Z');
    if (inizio == null || fine == null) return null;
    return (inizio: inizio, fine: fine);
  }
}
