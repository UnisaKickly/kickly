// Boundary FormAdesioneLega della tabella degli oggetti del RAD (§3.4.4.1.2):
// schermata della sezione "Leghe" in cui il Giocatore invitato inserisce e
// conferma il codice d'invito ricevuto (UC_LEG_1 passi 6-7, RF_LEG_2,
// mock-up UI_LEG_4 e UI_LEG_5).
//
// Ordine delle chiamate (non c'e' un sequence diagram):
// codice: VistaLeghe -> FormAdesioneLega ->
// GestioneAdesioneControl.uniscitiConCodice() -> LegaRepository
// .uniscitiConCodice() -> DashboardLega;
// link: rotta /lega/invito/:codice -> FormAdesioneLega(linkInvito) ->
// GestioneAdesioneControl.uniscitiConLink() -> DashboardLega.
// Chiama solo il Control (mai repository o SDK, DG9): la validazione del
// codice la fa il Control, qui si mostrano solo i suoi esiti (E2, D17).
// Il mock-up UI_LEG_4 mostra un'anteprima "Lega trovata": non c'e' perche' il
// Control non ha un metodo per leggerla e le RLS non mostrano una lega
// privata a chi non e' membro (decisione 3 del piano di KCK-312). Il codice segue D29
// (8 caratteri, nessun trattino) e non il "da 6 a 8" del mock-up
// (decisione 4 del piano di KCK-312).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/provider/gestione_lega_provider.dart';
import '../../../core/theme/tema_kickly.dart';
import '../domain/gestione_adesione_control.dart';
import '../domain/gestione_lega_control.dart';
import '../domain/lega.dart';

/// Schermata "Unisciti a una lega" (UI_LEG_4) con la schermata di codice non
/// valido (UI_LEG_5).
///
/// Senza [linkInvito] il Giocatore scrive il codice; con [linkInvito] la
/// schermata e' aperta da un link d'invito e il codice e' gia' compilato,
/// cosi' basta confermare (RNF_U_2: nessun dato da reinserire).
class FormAdesioneLega extends ConsumerStatefulWidget {
  /// Crea la schermata; [linkInvito] e [codiceDaLink] arrivano dalla rotta
  /// del link d'invito, null nell'inserimento manuale.
  const FormAdesioneLega({super.key, this.linkInvito, this.codiceDaLink});

  /// Link d'invito aperto dal Giocatore, passato cosi' com'e' al Control.
  final String? linkInvito;

  /// Codice letto dal link, solo da mostrare nel campo.
  final String? codiceDaLink;

  @override
  /// Crea lo stato con il codice, il caricamento e gli esiti del Control.
  ConsumerState<FormAdesioneLega> createState() => _FormAdesioneLegaState();
}

/// Testi della schermata di errore UI_LEG_5 per un invito non utilizzabile.
typedef _InvitoNonValido = ({String titolo, String descrizione});

/// Stato di FormAdesioneLega: codice, caricamento ed esiti del Control.
class _FormAdesioneLegaState extends ConsumerState<FormAdesioneLega> {
  late final TextEditingController _codice;

  /// True finche' si usa il link d'invito; "Riprova inserimento" passa al
  /// codice scritto a mano.
  late bool _daLink;

  /// True mentre la richiesta al Control e' in corso.
  bool _caricamento = false;

  /// Errore sotto il campo del codice (es. gia' membro, D17).
  String? _erroreCodice;

  /// Errore generale sopra il pulsante (rete, permesso, altro).
  String? _erroreGenerale;

  /// Invito non utilizzabile: se valorizzato si mostra UI_LEG_5 (E2).
  _InvitoNonValido? _invitoNonValido;

  @override
  /// Precompila il codice letto dal link, se la schermata viene da un link.
  void initState() {
    super.initState();
    _daLink = widget.linkInvito != null;
    _codice = TextEditingController(text: widget.codiceDaLink ?? '');
    _codice.addListener(_aggiornaPulsante);
  }

  @override
  /// Libera il controller del codice.
  void dispose() {
    _codice
      ..removeListener(_aggiornaPulsante)
      ..dispose();
    super.dispose();
  }

  /// Ridisegna la schermata quando il codice cambia, per attivare o
  /// disattivare il pulsante di conferma.
  void _aggiornaPulsante() => setState(() {});

  /// Invia il codice (o il link) al Control e, se va bene, apre la lega.
  ///
  /// Ogni eccezione del Control ha un esito specifico: codice, link o lega
  /// non validi aprono UI_LEG_5 (E2, "richiedendo un nuovo inserimento"),
  /// "gia' membro" va sotto il campo (D17), gli altri errori sopra il
  /// pulsante. In ogni caso nessuna iscrizione viene registrata.
  Future<void> _conferma() async {
    final GestioneAdesioneControl control = ref.read(
      gestioneAdesioneControlProvider,
    );
    final String? idGiocatore = ref.read(idGiocatoreAutenticatoProvider)();

    setState(() {
      _caricamento = true;
      _erroreCodice = null;
      _erroreGenerale = null;
    });
    if (idGiocatore == null) {
      _mostraEsito(() => _erroreGenerale = 'Sessione scaduta: accedi di nuovo');
      return;
    }

    final String codice = _codice.text.trim();
    try {
      final Lega lega = _daLink
          ? await control.uniscitiConLink(
              linkInvito: widget.linkInvito!,
              idGiocatore: idGiocatore,
            )
          : await control.uniscitiConCodice(
              codiceInvito: codice,
              idGiocatore: idGiocatore,
            );
      if (!mounted) return;
      _vaiAllaLega(lega);
    } on CodiceInvitoFormatoNonValidoException {
      _mostraEsito(
        () => _invitoNonValido = (
          titolo: 'Codice non valido',
          descrizione:
              'Il formato del codice d\'invito non è valido. Controlla che '
              'contenga 8 caratteri ammessi. Nessuna iscrizione è stata '
              'registrata.',
        ),
      );
    } on CodiceInvitoNonValidoException {
      _mostraEsito(
        () => _invitoNonValido = (
          titolo: 'Codice non valido',
          descrizione:
              'Il codice ${_codiceMostrato(codice)} non è valido o non '
              'corrisponde a nessuna lega attiva. Nessuna iscrizione è stata registrata.',
        ),
      );
    } on CodiceInvitoScadutoException {
      _mostraEsito(
        () => _invitoNonValido = (
          titolo: 'Codice scaduto',
          descrizione:
              'Il codice ${_codiceMostrato(codice)} non è valido o è '
              'scaduto. Chiedi all\'amministratore della lega un nuovo '
              'invito. Nessuna iscrizione è stata registrata.',
        ),
      );
    } on LinkInvitoNonValidoException {
      _mostraEsito(
        () => _invitoNonValido = (
          titolo: 'Link non valido',
          descrizione:
              'Il link d\'invito non è valido o non è più attivo. Nessuna '
              'iscrizione è stata registrata.',
        ),
      );
    } on LegaNonTrovataException {
      _mostraEsito(
        () => _invitoNonValido = (
          titolo: 'Lega non trovata',
          descrizione:
              'La lega dell\'invito non esiste più. Nessuna iscrizione è '
              'stata registrata.',
        ),
      );
    } on GiocatoreGiaMembroException catch (errore) {
      // D17: nessuna nuova adesione, messaggio "Sei gia' membro".
      _mostraEsito(() => _erroreCodice = errore.message);
    } on AppException catch (errore) {
      // Rete, permessi, database: ogni AppException ha gia' il messaggio
      // per l'utente; il codice resta nel campo per riprovare.
      _mostraEsito(() => _erroreGenerale = errore.message);
    } on Object {
      // Errore non previsto: messaggio generico, senza dettagli tecnici.
      _mostraEsito(
        () => _erroreGenerale = 'Si è verificato un errore. Riprova.',
      );
    }
  }

  /// Codice tra virgolette basse per i messaggi, o "inserito" se vuoto.
  static String _codiceMostrato(String codice) =>
      codice.isEmpty ? 'inserito' : '«${codice.toUpperCase()}»';

  /// Toglie il caricamento e applica l'esito, se la schermata e' aperta.
  void _mostraEsito(VoidCallback assegna) {
    if (!mounted) return;
    setState(() {
      _caricamento = false;
      assegna();
    });
  }

  /// Apre la dashboard della lega con il messaggio di conferma (passo 7).
  ///
  /// `go` sostituisce la pila: tornando indietro non si rivede il modulo.
  void _vaiAllaLega(Lega lega) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Ti sei unito alla lega «${lega.nome}»')),
    );
    context.go('/leghe/${lega.id}', extra: lega);
  }

  /// Torna al campo del codice da UI_LEG_5 (E2: nuovo inserimento).
  ///
  /// Se l'invito arrivava da un link, si passa al codice scritto a mano.
  void _riprova() {
    setState(() {
      _invitoNonValido = null;
      if (_daLink) {
        _daLink = false;
        _codice.clear();
      }
    });
  }

  /// Chiude la schermata senza unirsi (exit condition on failure).
  void _chiudi() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/leghe');
    }
  }

  @override
  /// Costruisce UI_LEG_4 o UI_LEG_5 con lo stile dei mock-up del RAD.
  Widget build(BuildContext context) {
    return Theme(
      data: TemaKickly.crea(),
      child: Builder(
        builder: (BuildContext context) {
          final TextTheme testo = Theme.of(context).textTheme;
          final _InvitoNonValido? invitoNonValido = _invitoNonValido;
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Chiudi',
                icon: const Icon(Icons.close),
                onPressed: _caricamento ? null : _chiudi,
              ),
              title: const Text('Unisciti a una lega'),
            ),
            body: SafeArea(
              child: invitoNonValido == null
                  ? _inserimento(testo)
                  : _nonValido(invitoNonValido, testo),
            ),
            bottomNavigationBar: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: invitoNonValido == null
                    ? _pulsanteConferma()
                    : FilledButton(
                        key: const Key('form_adesione_lega_riprova'),
                        onPressed: _riprova,
                        child: const Text('Riprova inserimento'),
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// Contenuto di UI_LEG_4: campo del codice e spiegazione dell'adesione.
  Widget _inserimento(TextTheme testo) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('CODICE INVITO', style: testo.labelMedium),
        const SizedBox(height: 8),
        TextField(
          key: const Key('form_adesione_lega_codice'),
          controller: _codice,
          enabled: !_caricamento,
          // Dal link il codice e' gia' compilato: non si reinserisce.
          readOnly: _daLink,
          // Lunghezza di D29; lo ricontrolla il Control.
          maxLength: GestioneLegaControl.lunghezzaCodiceInvito,
          textAlign: TextAlign.center,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.done,
          onSubmitted: (String _) => _puoConfermare ? _conferma() : null,
          style: const TextStyle(
            color: ColoriKickly.testo,
            fontSize: 24,
            fontWeight: FontWeight.w700,
            letterSpacing: 6,
          ),
          decoration: InputDecoration(
            hintText: 'KCK78X9P',
            // Il contatore "n/8" non c'e' nel mock-up.
            counterText: '',
            errorText: _erroreCodice,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          _daLink
              ? 'Codice ricevuto con il link d\'invito.'
              : '${GestioneLegaControl.lunghezzaCodiceInvito} caratteri, '
                    'inviato dall\'amministratore della lega.',
          style: const TextStyle(
            fontSize: 12,
            color: ColoriKickly.testoSecondario,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Unendoti verrai inserito nella lista partecipanti e riceverai le '
          'convocazioni per le partite della lega.',
          style: testo.bodyMedium?.copyWith(
            color: ColoriKickly.testoSecondario,
          ),
        ),
      ],
    );
  }

  /// True se c'e' un codice (o un link) da inviare e nessuna richiesta in
  /// corso.
  bool get _puoConfermare =>
      !_caricamento && (_daLink || _codice.text.trim().isNotEmpty);

  /// Pulsante "Conferma e unisciti" con l'eventuale errore generale sopra.
  Widget _pulsanteConferma() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_erroreGenerale != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _erroreGenerale!,
              key: const Key('form_adesione_lega_errore'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: ColoriKickly.errore),
            ),
          ),
        FilledButton(
          key: const Key('form_adesione_lega_conferma'),
          onPressed: _puoConfermare ? _conferma : null,
          child: _caricamento
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.black,
                  ),
                )
              : const Text('Conferma e unisciti'),
        ),
      ],
    );
  }

  /// Contenuto di UI_LEG_5: esito negativo e cosa puo' fare il Giocatore.
  ///
  /// Il pulsante "Contatta l'amministratore" del mock-up non c'e': nessun
  /// requisito lo descrive (decisione 6 del piano di KCK-312). Manca anche il suggerimento
  /// sul numero massimo di membri, che le leghe non hanno nel RAD.
  Widget _nonValido(_InvitoNonValido esito, TextTheme testo) {
    return ListView(
      key: const Key('form_adesione_lega_non_valido'),
      padding: const EdgeInsets.all(16),
      children: [
        const SizedBox(height: 24),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: ColoriKickly.errore.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.error_outline,
              color: ColoriKickly.errore,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          esito.titolo,
          textAlign: TextAlign.center,
          style: testo.headlineSmall?.copyWith(
            color: ColoriKickly.testo,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          esito.descrizione,
          key: const Key('form_adesione_lega_descrizione_errore'),
          textAlign: TextAlign.center,
          style: testo.bodyLarge?.copyWith(color: ColoriKickly.testoSecondario),
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('COSA PUOI FARE', style: testo.labelMedium),
                const SizedBox(height: 8),
                _suggerimento(
                  'Controlla lettere e numeri del codice inserito.',
                  testo,
                ),
                const Divider(color: ColoriKickly.bordo),
                _suggerimento(
                  'Chiedi all\'amministratore della lega un nuovo codice o '
                  'un link d\'invito diretto.',
                  testo,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Riga della card "Cosa puoi fare" di UI_LEG_5.
  Widget _suggerimento(String testoSuggerimento, TextTheme testo) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      testoSuggerimento,
      style: testo.bodyMedium?.copyWith(color: ColoriKickly.testo),
    ),
  );
}
