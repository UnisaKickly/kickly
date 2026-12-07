// Segnaposto di caricamento delle liste (KCK-399).
//
// Al posto della rotellina su schermo vuoto mostra alcune card grigie che
// pulsano, con la stessa forma delle card vere: la schermata non "salta"
// quando arrivano i dati. L'idea viene dal prototipo renatomancino/kickly.
import 'package:flutter/material.dart';

import '../theme/tema_kickly.dart';

/// Elenco di card finte che pulsano mentre una schermata carica i dati.
class SegnapostoCaricamento extends StatefulWidget {
  /// Crea il segnaposto con [numeroCard] card alte [altezzaCard].
  const SegnapostoCaricamento({
    super.key,
    this.numeroCard = 3,
    this.altezzaCard = 88,
    this.margine = const EdgeInsets.all(16),
  });

  /// Quante card finte mostrare.
  final int numeroCard;

  /// Altezza di ogni card finta.
  final double altezzaCard;

  /// Spazio attorno all'elenco.
  final EdgeInsets margine;

  @override
  /// Crea lo stato che anima la pulsazione.
  State<SegnapostoCaricamento> createState() => _SegnapostoCaricamentoState();
}

/// Anima l'opacita' delle card avanti e indietro finche' il widget e' visibile.
class _SegnapostoCaricamentoState extends State<SegnapostoCaricamento>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controllo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  /// Chi ha chiesto di ridurre le animazioni vede le card ferme.
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controllo.stop();
    } else if (!_controllo.isAnimating) {
      _controllo.repeat(reverse: true);
    }
  }

  @override
  /// Ferma l'animazione quando la schermata ha finito di caricare.
  void dispose() {
    _controllo.dispose();
    super.dispose();
  }

  @override
  /// Disegna le card finte; lo screen reader legge solo «Caricamento in corso».
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Caricamento in corso',
      liveRegion: true,
      child: ExcludeSemantics(
        child: FadeTransition(
          opacity: Tween<double>(begin: 0.45, end: 1).animate(_controllo),
          // Scorrimento disattivato e ritaglio: su schermi bassi (telefono in
          // orizzontale) le card in piu' vengono tagliate invece di dare un
          // errore di overflow.
          child: ClipRect(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: widget.margine,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < widget.numeroCard; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Container(
                      height: widget.altezzaCard,
                      decoration: BoxDecoration(
                        color: ColoriKickly.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: ColoriKickly.bordo),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
