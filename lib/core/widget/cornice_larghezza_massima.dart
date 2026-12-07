// Cornice dell'app su schermi larghi (KCK-399, report del test 06/12, C15).
//
// I mock-up del RAD sono disegnati per il telefono: su desktop o tablet le
// card occupavano tutta la larghezza (1280 px) e diventavano difficili da
// leggere. La cornice centra l'app in una colonna larga al massimo come un
// telefono grande, con lo sfondo del tema ai lati.
import 'package:flutter/material.dart';

import '../theme/tema_kickly.dart';

/// Centra il contenuto dell'app in una colonna di larghezza massima.
class CorniceLarghezzaMassima extends StatelessWidget {
  /// Crea la cornice attorno a [figlio].
  const CorniceLarghezzaMassima({super.key, required this.figlio});

  /// Larghezza massima della colonna, in pixel logici.
  static const double larghezzaMassima = 600;

  /// Contenuto dell'app (il Navigator del router).
  final Widget? figlio;

  @override
  /// Su schermi stretti non cambia nulla; oltre [larghezzaMassima] centra.
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double larghezza = media.size.width < larghezzaMassima
        ? media.size.width
        : larghezzaMassima;
    return ColoredBox(
      color: ColoriKickly.sfondo,
      child: Center(
        child: SizedBox(
          width: larghezza,
          // Anche MediaQuery riporta la larghezza della colonna, cosi' chi
          // la legge per dimensionare un widget usa quella giusta.
          child: MediaQuery(
            data: media.copyWith(size: Size(larghezza, media.size.height)),
            child: figlio ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}
