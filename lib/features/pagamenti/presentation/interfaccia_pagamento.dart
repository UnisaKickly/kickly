import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/theme/tema_kickly.dart';
import '../domain/gestione_transazioni_control.dart';
import '../domain/quota.dart';

/// Mostra il riepilogo della quota e l'esito del pagamento (UC_PAG_1).
class InterfacciaPagamento extends StatefulWidget {
  /// Crea l'interfaccia con gli identificativi e i metadati disponibili.
  const InterfacciaPagamento({
    super.key,
    required this.control,
    required this.quotaId,
    required this.partitaId,
    this.titoloPartita,
    this.nomeCampo,
    this.costoCampo,
    this.numPartecipanti,
  });

  /// Control che legge la quota e avvia la Checkout senza dipendere da SDK.
  final GestioneTransazioniControl control;

  /// Identificativo della quota da pagare.
  final String quotaId;

  /// Identificativo della partita a cui appartiene la quota.
  final String partitaId;

  /// Nome della partita, se passato dalla schermata chiamante.
  final String? titoloPartita;

  /// Nome del campo, se passato dalla schermata chiamante.
  final String? nomeCampo;

  /// Costo complessivo del campo, se disponibile.
  final double? costoCampo;

  /// Numero di partecipanti previsto, se disponibile.
  final int? numPartecipanti;

  @override
  /// Crea lo stato che gestisce letture, checkout e ritorno all'app.
  State<InterfacciaPagamento> createState() => _InterfacciaPagamentoState();
}

/// Mantiene aggiornato l'esito della quota durante il passaggio alla Checkout.
class _InterfacciaPagamentoState extends State<InterfacciaPagamento>
    with WidgetsBindingObserver {
  Quota? _quota;
  int? _quoteMancanti;
  bool _caricamento = true;
  bool _quotaVersata = false;
  bool _checkoutAvviata = false;
  bool _verificaEsitoNecessaria = false;
  bool _riprovaConsentito = false;
  String? _errore;

  @override
  /// Registra l'ascolto del rientro dalla Checkout e avvia la lettura iniziale.
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _caricaRiepilogo();
  }

  @override
  /// Rimuove l'ascolto del ciclo di vita per non trattenere lo stato del widget.
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Rilegge la quota al rientro dalla Checkout per mostrare solo esiti confermati.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _checkoutAvviata) {
      _checkoutAvviata = false;
      _caricaRiepilogo(verificaEsito: true);
    }
  }

  /// Carica i dati del riepilogo o verifica se il webhook ha registrato il pagamento.
  Future<void> _caricaRiepilogo({bool verificaEsito = false}) async {
    setState(() {
      _caricamento = true;
      _errore = null;
    });

    try {
      final risultato = await widget.control.richiediRiepilogo(
        widget.quotaId,
        widget.partitaId,
        verificaEsito: verificaEsito,
      );
      if (!mounted) {
        return;
      }

      final bool versata =
          risultato.quota.statoVersamento == StatoVersamento.versata;
      // Pagamento gia' registrato come fallito dal server: si segnala il
      // mancato addebito e si consente un nuovo tentativo (UC_PAG_1 E1).
      final bool fallito = !versata && risultato.ultimoPagamentoFallito;
      setState(() {
        _quota = risultato.quota;
        _quoteMancanti = risultato.quoteMancanti;
        _quotaVersata = versata;
        _caricamento = false;
        _verificaEsitoNecessaria = verificaEsito && !versata && !fallito;
        _riprovaConsentito = fallito;
        _errore = fallito
            ? 'Il pagamento non è andato a buon fine. Nessun importo è stato '
                  'addebitato e la tua quota risulta ancora da versare.'
            : verificaEsito && !versata
            ? 'Non abbiamo ancora ricevuto conferma. Verifica l’esito prima '
                  'di riprovare.'
            : null;
      });
    } on AppException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _caricamento = false;
        _verificaEsitoNecessaria = verificaEsito;
        _riprovaConsentito = false;
        _errore = verificaEsito
            ? 'Non è stato possibile verificare l’esito. Controlla la rete e '
                  'verifica di nuovo prima di riprovare.'
            : error.message;
      });
    }
  }

  /// Richiede al Control l'URL Checkout e lo apre senza gestire dati di carta.
  Future<void> _confermaPagamento() async {
    setState(() {
      _caricamento = true;
      _errore = null;
      _verificaEsitoNecessaria = false;
      _riprovaConsentito = false;
    });

    try {
      final esito = await widget.control.avviaPagamento(widget.quotaId);
      final String? checkoutUrl = esito.checkoutUrl;
      final Uri? checkoutUri = checkoutUrl == null
          ? null
          : Uri.tryParse(checkoutUrl);
      if (checkoutUri == null ||
          checkoutUri.scheme != 'https' ||
          checkoutUri.host.isEmpty) {
        _mostraErrore(
          'Non è stato possibile aprire il pagamento. Riprova.',
          riprovaConsentito: true,
        );
        return;
      }

      final bool aperta = await launchUrl(
        checkoutUri,
        mode: LaunchMode.externalApplication,
      );
      if (!mounted) {
        return;
      }
      if (!aperta) {
        _mostraErrore(
          'Non è stato possibile aprire il pagamento. Riprova.',
          riprovaConsentito: true,
        );
        return;
      }
      setState(() {
        _caricamento = false;
        _checkoutAvviata = true;
      });
    } on PartitaNonCompletaException catch (error) {
      _mostraErrore(error.message);
    } on QuotaGiaVersataException {
      await _caricaRiepilogo();
    } on QuotaNonPagabileException catch (error) {
      _mostraErrore(error.message);
    } on TermineVersamentoScadutoException {
      _mostraErrore(
        'Il termine per il versamento è scaduto e la partita è stata '
        'annullata. Le quote già versate saranno rimborsate.',
      );
    } on PagamentoAnnullatoException catch (error) {
      _mostraErrore(error.message, riprovaConsentito: true);
    } on PagamentoRifiutatoException {
      _mostraErrore(
        'Il fornitore ha rifiutato l\'addebito. Nessun importo è stato '
        'addebitato e la tua quota risulta ancora da versare.',
        riprovaConsentito: true,
      );
    } on EsitoPagamentoNonPervenutoException catch (error) {
      _mostraErrore(error.message, verificaEsitoNecessaria: true);
    } on AppException catch (error) {
      // Una richiesta interrotta potrebbe essere arrivata al fornitore:
      // prima di consentire un altro tentativo si verifica la quota.
      _mostraErrore(error.message, verificaEsitoNecessaria: true);
    } on Exception {
      _mostraErrore(
        'Non è stato possibile aprire il pagamento. Riprova.',
        riprovaConsentito: true,
      );
    }
  }

  /// Aggiorna lo stato visibile dopo un errore, senza nascondere la causa.
  void _mostraErrore(
    String messaggio, {
    bool riprovaConsentito = false,
    bool verificaEsitoNecessaria = false,
  }) {
    if (!mounted) {
      return;
    }
    setState(() {
      _caricamento = false;
      _errore = messaggio;
      _riprovaConsentito = riprovaConsentito;
      _verificaEsitoNecessaria = verificaEsitoNecessaria;
    });
  }

  /// Torna alla schermata chiamante, con la dashboard come fallback per link diretti.
  void _tornaAllaPartita() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/dashboard');
    }
  }

  @override
  /// Seleziona riepilogo, conferma o errore in base all'esito verificato.
  Widget build(BuildContext context) {
    if (_caricamento) {
      return _pagina(
        titolo: 'Riepilogo pagamento',
        contenuto: const Center(
          child: CircularProgressIndicator(color: ColoriKickly.accento),
        ),
        azioni: const [],
      );
    }
    if (_quotaVersata && _quota != null) {
      return _buildEsitoPositivo(_quota!);
    }
    if (_errore != null) {
      return _buildEsitoNegativo(_errore!);
    }
    if (_quota == null) {
      return _buildEsitoNegativo(
        'I dati della quota non sono disponibili. Riprova.',
      );
    }
    return _buildRiepilogo(_quota!);
  }

  /// Costruisce UI_PAG_2 con importo, scadenza e quote ancora da versare.
  Widget _buildRiepilogo(Quota quota) {
    final String titoloPartita = _valoreMetadata(
      widget.titoloPartita,
      'Partita',
    );
    final String nomeCampo = _valoreMetadata(widget.nomeCampo, 'Campo');
    final bool termineScaduto = DateTime.now().isAfter(quota.termineVersamento);

    return _pagina(
      titolo: 'Riepilogo pagamento',
      contenuto: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 24),
          Text(
            'IMPORTO DELLA TUA QUOTA',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 8),
          Text(
            _euro(quota.importo),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ColoriKickly.testo,
              fontSize: 38,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          _scheda(
            figli: [
              _riga('Partita', titoloPartita),
              _riga('Campo', nomeCampo),
              if (widget.costoCampo != null) ...[
                const Divider(color: ColoriKickly.bordo, height: 20),
                _riga('Costo del campo', _euro(widget.costoCampo!)),
              ],
              _riga(
                'Diviso per',
                widget.numPartecipanti == null
                    ? '—'
                    : '${widget.numPartecipanti} giocatori',
              ),
            ],
          ),
          const SizedBox(height: 14),
          _scheda(
            figli: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Quote ancora mancanti',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '${_quoteMancanti ?? '—'}',
                    style: const TextStyle(
                      color: ColoriKickly.testo,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Versa entro ${_dataOra(quota.termineVersamento)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              if (termineScaduto) ...[
                const SizedBox(height: 8),
                const Text(
                  'Il termine per il versamento è scaduto e la partita è '
                  'stata annullata. Le quote già versate saranno rimborsate.',
                  style: TextStyle(
                    color: ColoriKickly.errore,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              const Text(
                'Il campo viene prenotato quando tutte le quote risultano '
                'versate. Se la scadenza passa senza che siano state raccolte, '
                'la partita è annullata e le quote già versate vengono '
                'rimborsate.',
                style: TextStyle(color: ColoriKickly.testoSecondario),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Il pagamento è gestito da un fornitore esterno. Kickly non riceve '
            'né conserva i dati della tua carta.',
            style: TextStyle(color: ColoriKickly.testoSecondario, fontSize: 13),
          ),
        ],
      ),
      azioni: [
        FilledButton(
          onPressed: termineScaduto ? null : _confermaPagamento,
          child: const Text('Conferma e paga'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: _tornaAllaPartita,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            foregroundColor: ColoriKickly.testo,
            side: const BorderSide(color: ColoriKickly.bordo),
          ),
          child: const Text('Annulla'),
        ),
      ],
    );
  }

  /// Costruisce UI_PAG_3 solo quando il repository conferma quota versata.
  Widget _buildEsitoPositivo(Quota quota) {
    final int? partecipanti = widget.numPartecipanti;
    final int? quoteMancanti = _quoteMancanti;
    final int? quoteVersate = partecipanti == null || quoteMancanti == null
        ? null
        : (partecipanti - quoteMancanti).clamp(0, partecipanti).toInt();

    return _pagina(
      titolo: 'Esito pagamento',
      contenuto: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 48),
          const Icon(Icons.check_circle, color: ColoriKickly.accento, size: 78),
          const SizedBox(height: 16),
          const Text(
            'Quota versata',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ColoriKickly.testo,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Hai versato ${_euro(quota.importo)} per '
            '${_valoreMetadata(widget.titoloPartita, 'la partita')}.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ColoriKickly.testoSecondario,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 24),
          _scheda(
            figli: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'QUOTE VERSATE',
                      style: TextStyle(
                        color: ColoriKickly.testoSecondario,
                        fontSize: 12,
                        letterSpacing: 1.2,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    quoteVersate == null
                        ? '${quoteMancanti ?? '—'} quote ancora da versare'
                        : '$quoteVersate di $partecipanti',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              if (quoteVersate != null &&
                  partecipanti != null &&
                  partecipanti > 0) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: quoteVersate / partecipanti,
                  backgroundColor: ColoriKickly.bordo,
                  color: ColoriKickly.accento,
                  minHeight: 4,
                ),
              ],
              const SizedBox(height: 10),
              Text(
                quoteMancanti == 0
                    ? 'Tutte le quote risultano versate. La partita è '
                          'pronta per la conferma della prenotazione.'
                    : 'Mancano ancora ${quoteMancanti ?? 'altre'} quote '
                          'perché il campo venga prenotato. Riceverai una '
                          'notifica quando la partita sarà confermata.',
                style: const TextStyle(color: ColoriKickly.testoSecondario),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'La ricevuta del pagamento è disponibile nello storico del tuo '
            'profilo.',
            style: TextStyle(color: ColoriKickly.testoSecondario, fontSize: 13),
          ),
        ],
      ),
      azioni: [
        FilledButton(
          onPressed: _tornaAllaPartita,
          child: const Text('Torna alla partita'),
        ),
      ],
    );
  }

  /// Costruisce UI_PAG_4 con un'azione sicura coerente con il tipo di errore.
  Widget _buildEsitoNegativo(String messaggio) {
    final bool verificaNecessaria = _verificaEsitoNecessaria;
    final bool riprovaConsentito = _riprovaConsentito;
    final Quota? quota = _quota;
    final bool termineScaduto =
        quota != null && DateTime.now().isAfter(quota.termineVersamento);

    return _pagina(
      titolo: 'Esito pagamento',
      contenuto: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 44),
          const Icon(Icons.error_outline, color: ColoriKickly.errore, size: 78),
          const SizedBox(height: 16),
          const Text(
            'Pagamento non riuscito',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ColoriKickly.testo,
              fontSize: 23,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            messaggio,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: ColoriKickly.testoSecondario,
              fontSize: 15,
            ),
          ),
          if (quota != null) ...[
            const SizedBox(height: 22),
            _scheda(
              figli: [
                _riga('La tua quota', _euro(quota.importo)),
                const Divider(color: ColoriKickly.bordo, height: 20),
                if (!termineScaduto) ...[
                  Text(
                    'Puoi versarla entro '
                    '${_dataOra(quota.termineVersamento)}.',
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Passata la scadenza senza tutte le quote, la partita '
                    'viene annullata e le quote già versate vengono '
                    'rimborsate.',
                    style: TextStyle(color: ColoriKickly.testoSecondario),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
      azioni: [
        if (verificaNecessaria)
          FilledButton(
            onPressed: () => _caricaRiepilogo(verificaEsito: true),
            child: const Text('Verifica esito'),
          )
        else if (riprovaConsentito && !termineScaduto)
          FilledButton(
            onPressed: _confermaPagamento,
            child: const Text('Riprova il pagamento'),
          )
        else if (quota == null)
          FilledButton(
            onPressed: _caricaRiepilogo,
            child: const Text('Riprova'),
          ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: _tornaAllaPartita,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(52),
            shape: const StadiumBorder(),
            foregroundColor: ColoriKickly.testo,
            side: const BorderSide(color: ColoriKickly.bordo),
          ),
          child: const Text('Torna alla partita'),
        ),
      ],
    );
  }

  /// Mantiene la struttura comune delle tre viste e ancora le azioni in basso.
  Widget _pagina({
    required String titolo,
    required Widget contenuto,
    required List<Widget> azioni,
  }) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Torna alla partita',
          onPressed: _tornaAllaPartita,
          icon: const Icon(Icons.close),
        ),
        title: Text(titolo),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: contenuto,
              ),
            ),
            if (azioni.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: azioni,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Crea una card con il bordo e il fondo condivisi dai mock-up Kickly.
  Widget _scheda({required List<Widget> figli}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: figli,
        ),
      ),
    );
  }

  /// Allinea etichetta e valore per i dettagli di partita e pagamento.
  Widget _riga(String etichetta, String valore) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              etichetta,
              style: const TextStyle(color: ColoriKickly.testoSecondario),
            ),
          ),
          Flexible(
            child: Text(
              valore,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  /// Evita etichette vuote quando la schermata chiamante non passa metadati.
  String _valoreMetadata(String? valore, String ripiego) {
    final String? pulito = valore?.trim();
    return pulito == null || pulito.isEmpty ? ripiego : pulito;
  }

  /// Formatta l'importo in euro con la virgola decimale usata dai mock-up.
  String _euro(double importo) {
    return '€ ${importo.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  /// Mostra il termine di versamento in italiano e nell'ora locale.
  String _dataOra(DateTime termine) {
    const List<String> giorni = [
      'lunedì',
      'martedì',
      'mercoledì',
      'giovedì',
      'venerdì',
      'sabato',
      'domenica',
    ];
    const List<String> mesi = [
      'gennaio',
      'febbraio',
      'marzo',
      'aprile',
      'maggio',
      'giugno',
      'luglio',
      'agosto',
      'settembre',
      'ottobre',
      'novembre',
      'dicembre',
    ];
    final DateTime locale = termine.toLocal();
    final String ora = locale.hour.toString().padLeft(2, '0');
    final String minuti = locale.minute.toString().padLeft(2, '0');
    return '${giorni[locale.weekday - 1]} ${locale.day} '
        '${mesi[locale.month - 1]}, $ora:$minuti';
  }
}
