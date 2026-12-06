// Widget test dei flussi di lega specificati in C12_TCS.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickly/core/provider/gestione_lega_provider.dart';
import 'package:kickly/features/leghe/domain/gestione_lega_control.dart';
import 'package:kickly/features/leghe/domain/lega.dart';
import 'package:kickly/features/leghe/domain/lega_repository.dart';
import 'package:kickly/features/leghe/presentation/dashboard_lega.dart';
import 'package:kickly/features/partite/domain/partita.dart';
import 'package:mocktail/mocktail.dart';

/// Control mockato per verificare il caricamento autorevole della dashboard.
class _GestioneLegaControlMock extends Mock implements GestioneLegaControl {}

void main() {
  const String idLega = 'lega-test';
  const String idGiocatore = 'giocatore-test';

  // TC_2.1_10: l'admin salva un nome univoco e la dashboard mostra i dati aggiornati.
  testWidgets('tc_2_1_10_dashboard_mostra_il_nome_salvato_dal_control', (
    WidgetTester tester,
  ) async {
    final _GestioneLegaControlMock control = _GestioneLegaControlMock();
    int caricamenti = 0;
    const Lega legaIniziale = Lega(
      id: idLega,
      nome: 'Amici del Calcetto',
      tipologiaMatch: TipologiaMatch.cinqueVsCinque,
      privacy: PrivacyLega.privata,
    );
    const Lega legaAggiornata = Lega(
      id: idLega,
      nome: 'Amici del Giovedì',
      tipologiaMatch: TipologiaMatch.cinqueVsCinque,
      privacy: PrivacyLega.privata,
    );
    when(
      () => control.visualizzaDashboardLega(
        idLega: idLega,
        idGiocatore: idGiocatore,
      ),
    ).thenAnswer((_) async {
      caricamenti++;
      final bool aggiornata = caricamenti > 1;
      return (
        lega: aggiornata ? legaAggiornata : legaIniziale,
        membri: <MembroLega>[
          (
            idGiocatore: idGiocatore,
            nome: 'Giocatore',
            cognome: 'Test',
            amministratore: true,
          ),
        ],
        amministratore: true,
        prossimePartite: const <Partita>[],
        storico: const <Partita>[],
      );
    });

    Lega extraRotta = legaIniziale;
    late StateSetter aggiornaDashboard;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          gestioneLegaControlProvider.overrideWithValue(control),
          idGiocatoreAutenticatoProvider.overrideWithValue(() => idGiocatore),
        ],
        child: MaterialApp(
          home: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              aggiornaDashboard = setState;
              return DashboardLega(
                key: const ValueKey<String>('dashboard-lega'),
                idLega: idLega,
                lega: extraRotta,
              );
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(legaIniziale.nome), findsOneWidget);

    extraRotta = legaAggiornata;
    aggiornaDashboard(() {});
    await tester.pumpAndSettle();

    expect(find.text(legaAggiornata.nome), findsOneWidget);
    verify(
      () => control.visualizzaDashboardLega(
        idLega: idLega,
        idGiocatore: idGiocatore,
      ),
    ).called(2);
  });
}
