// Control PrenotazioneControl della tabella degli oggetti del RAD (UC_PAR_1):
// verifica la disponibilita' del Campo e prenota lo slot della partita.
//
// Ordine delle chiamate (SD_UC_PAR_1): GestionePartitaControl.richiediRiepilogo
// -> verificaSlot -> GestioneCampiControl.getDisponibilita (D26) ->
// PrenotazioneRepository.findSlotOccupati (decisione B di KCK-313).
// GestionePartitaControl.finalizzaCreazione -> prenotaSlot ->
// PrenotazioneRepository.creaPartitaConSlot, una sola operazione atomica che
// sostituisce i due passi create Partita + prenotaSlot del sequence
// (decisione C di KCK-313).
//
// KCK-313 fase 1: ci sono solo le costanti e l'interpretazione degli orari.
// verificaSlot e prenotaSlot arrivano in fase 2, quando PrenotazioneRepository
// avra' findSlotOccupati e creaPartitaConSlot.
import '../../strutture/domain/gestione_campi_control.dart';
import 'prenotazione_repository.dart';

/// Verifica e prenota gli slot dei campi per le partite.
class PrenotazioneControl {
  /// Crea il Control con il repository delle prenotazioni e il Control dei
  /// campi, da cui legge gli orari di disponibilita' (D26).
  PrenotazioneControl({
    required this.prenotazioneRepository,
    required this.gestioneCampiControl,
  });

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

  /// Persiste le prenotazioni e legge gli slot occupati (fase 2).
  final PrenotazioneRepository prenotazioneRepository;

  /// Fornisce gli orari di disponibilita' del Campo (D26).
  final GestioneCampiControl gestioneCampiControl;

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

  /// Interpreta `Campo.orariDisponibilita`.
  ///
  /// Restituisce i giorni (valori di `DateTime.weekday`) e la fascia in
  /// minuti dalla mezzanotte, oppure null se il testo non e' nel formato della
  /// decisione G. Non sono validi il giro di settimana (es. "ven-lun") e una
  /// fascia che non finisce dopo l'inizio. Un campo con orari non
  /// interpretabili si tratta come non disponibile.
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

  /// Vero se lo slot che inizia a [inizio] e dura [durataSlot] sta tutto
  /// dentro la fascia di [orariDisponibilita].
  ///
  /// Giorno e orario si confrontano sull'ora LOCALE (decisione G): la fascia
  /// del campo e' scritta in ora locale. Poiche' la chiusura e' al massimo
  /// 23:59, uno slot che passa la mezzanotte non e' mai dentro la fascia.
  // ignore: unused_element
  static bool _slotNellaFascia(String orariDisponibilita, DateTime inizio) {
    // TODO(KCK-313 fase 2): lo usa verificaSlot; togliere l'ignore sopra.
    final fascia = _interpretaOrariDisponibilita(orariDisponibilita);
    if (fascia == null) return false;

    final locale = inizio.toLocal();
    final inizioMinuti = locale.hour * 60 + locale.minute;
    final fineMinuti = inizioMinuti + durataSlot.inMinutes;
    return fascia.giorni.contains(locale.weekday) &&
        inizioMinuti >= fascia.apertura &&
        fineMinuti <= fascia.chiusura;
  }
}
