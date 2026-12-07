import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/tema_kickly.dart';

/// Shell condivisa con le quattro destinazioni della navigazione principale.
class ShellNavigazionePrincipale extends StatelessWidget {
  /// Crea la shell collegata ai navigatori mantenuti da GoRouter.
  const ShellNavigazionePrincipale({required this.navigationShell, super.key});

  /// Navigator della sezione selezionata e stato delle altre sezioni.
  final StatefulNavigationShell navigationShell;

  @override
  /// Mostra la barra inferiore e l'intestazione sulle sezioni senza AppBar propria.
  Widget build(BuildContext context) {
    final int sezioneSelezionata = navigationShell.currentIndex;

    return Scaffold(
      appBar: sezioneSelezionata < 2 ? _intestazione() : null,
      body: navigationShell,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: ColoriKickly.bordo)),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: sezioneSelezionata,
          onTap: _selezionaSezione,
          backgroundColor: ColoriKickly.sfondo,
          selectedItemColor: ColoriKickly.accento,
          unselectedItemColor: ColoriKickly.testoSecondario,
          selectedFontSize: 12,
          unselectedFontSize: 12,
          elevation: 0,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.calendar_month_outlined),
              activeIcon: Icon(Icons.calendar_month),
              label: 'Partite',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.emoji_events_outlined),
              activeIcon: Icon(Icons.emoji_events),
              label: 'Leghe',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: 'Profilo',
            ),
          ],
        ),
      ),
    );
  }

  /// Costruisce l'intestazione del mock-up per Home e Partite.
  PreferredSizeWidget _intestazione() {
    return AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.asset(
              'assets/images/logo_kickly.png',
              width: 24,
              height: 24,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.sports_soccer,
                color: Colors.black,
                size: 16,
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'KICKLY',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.8,
            ),
          ),
        ],
      ),
      actions: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 8),
          child: Tooltip(
            message: 'Notifiche',
            child: Icon(Icons.notifications_none, color: ColoriKickly.testo),
          ),
        ),
        IconButton(
          tooltip: 'Profilo',
          onPressed: () => navigationShell.goBranch(3),
          icon: const Icon(Icons.person_outline),
        ),
      ],
    );
  }

  /// Seleziona una sezione senza perdere lo stato mantenuto dal suo navigator.
  void _selezionaSezione(int indice) {
    navigationShell.goBranch(
      indice,
      initialLocation: indice == navigationShell.currentIndex,
    );
  }
}
