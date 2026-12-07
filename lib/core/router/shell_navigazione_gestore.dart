import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/tema_kickly.dart';

/// Shell del Gestore del Campo con le quattro destinazioni del percorso
/// NP_GES: Home, Campi, Prenotazioni (accrediti) e Profilo.
///
/// Il Gestore non vede le sezioni del Giocatore (Partite, Leghe): ha una
/// navigazione propria, come previsto dal RAD (DashboardGestore).
class ShellNavigazioneGestore extends StatelessWidget {
  /// Crea la shell collegata ai navigatori mantenuti da GoRouter.
  const ShellNavigazioneGestore({required this.navigationShell, super.key});

  /// Navigator della sezione selezionata e stato delle altre sezioni.
  final StatefulNavigationShell navigationShell;

  @override
  /// Mostra l'intestazione con il marchio e la barra inferiore.
  Widget build(BuildContext context) {
    final int sezioneSelezionata = navigationShell.currentIndex;

    return Scaffold(
      appBar: AppBar(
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
              'KICKLY · GESTORE',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
              ),
            ),
          ],
        ),
      ),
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
              icon: Icon(Icons.stadium_outlined),
              activeIcon: Icon(Icons.stadium),
              label: 'Campi',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.payments_outlined),
              activeIcon: Icon(Icons.payments),
              label: 'Prenotazioni',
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

  /// Seleziona una sezione senza perdere lo stato mantenuto dal suo navigator.
  void _selezionaSezione(int indice) {
    navigationShell.goBranch(
      indice,
      initialLocation: indice == navigationShell.currentIndex,
    );
  }
}
