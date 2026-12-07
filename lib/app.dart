// Widget radice dell'app Kickly (KCK-194).
//
// Collega tema e routing condivisi. Contiene anche le schermate segnaposto
// delle rotte ancora senza Boundary vera (UI_1, UI_2): servono solo a far
// funzionare la navigazione e vanno eliminate da qui quando i ticket
// dei casi d'uso creano le
// Boundary vere in lib/features/<sottosistema>/presentation/, altrimenti ci
// sarebbero due classi con lo stesso nome.
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'features/utenza/domain/registrazione_control.dart';

// Le Boundary vere restano esportate da app.dart per il router e i test shell.
export 'features/utenza/presentation/form_login.dart' show FormLogin;
export 'features/utenza/presentation/form_registrazione.dart'
    show FormRegistrazione;
import 'core/theme/tema_kickly.dart';
import 'core/widget/cornice_larghezza_massima.dart';

/// Applica tema e routing condivisi all'app Kickly.
class KicklyApp extends StatefulWidget {
  /// Crea l'app con sessione non autenticata e Control opzionale per i test shell.
  const KicklyApp({
    super.key,
    this.sessioneProvider = const SessioneNonAutenticata(),
    this.registrazioneControl,
  });

  /// Sessione iniettabile che decide i reindirizzamenti del router.
  final SessioneProvider sessioneProvider;

  /// Control passato alle Boundary del flusso di registrazione.
  ///
  /// Può essere null solo nelle schermate shell dei test che non eseguono
  /// operazioni di registrazione.
  final RegistrazioneControl? registrazioneControl;

  @override
  /// Crea lo stato che conserva il router per tutta la vita del widget.
  State<KicklyApp> createState() => _KicklyAppState();
}

/// Mantiene una sola istanza del router durante il ciclo di vita dell'app.
class _KicklyAppState extends State<KicklyApp> {
  late final AppRouter _appRouter;

  @override
  /// Costruisce il router una sola volta prima del primo frame.
  void initState() {
    super.initState();
    _appRouter = AppRouter(
      sessioneProvider: widget.sessioneProvider,
      registrazioneControl: widget.registrazioneControl,
    );
  }

  @override
  /// Collega tema e router alla radice Material dell'applicazione.
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Kickly',
      debugShowCheckedModeBanner: false,
      theme: TemaKickly.crea(),
      // App solo in italiano (KCK-399): calendario, orologio a 24 ore, date
      // come «mar 8 dic» e testi letti dagli screen reader in italiano.
      locale: const Locale('it'),
      supportedLocales: const [Locale('it')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: _appRouter.router,
      // Testo di sistema entro 0,85-1,3 e, su schermi larghi, app centrata
      // in una colonna come un telefono (KCK-399).
      builder: (BuildContext context, Widget? figlio) =>
          TemaKickly.limitaScalaTesto(
            context,
            CorniceLarghezzaMassima(figlio: figlio),
          ),
    );
  }
}

/// Mostra l'ingresso pubblico dell'app prima dell'autenticazione (UI_1).
///
/// Oltre al messaggio di benvenuto offre i due punti d'ingresso del mock-up:
/// "Registrati" porta alla registrazione (UC_ACC_1) e "Accedi" al login
/// (RF_ACC_3). Senza questi pulsanti, su un telefono non c'e' modo di
/// raggiungere le due schermate (non c'e' una barra dell'indirizzo): KCK-277.
class SchermataIniziale extends StatelessWidget {
  /// Crea la schermata iniziale.
  const SchermataIniziale({super.key});

  /// Chiave del pulsante che apre la registrazione (usata dai test).
  static const chiaveRegistrati = ValueKey<String>(
    'schermata_iniziale_registrati',
  );

  /// Chiave del pulsante che apre il login (usata dai test).
  static const chiaveAccedi = ValueKey<String>('schermata_iniziale_accedi');

  @override
  /// Costruisce il contenuto pubblico mostrato prima dell'autenticazione.
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // Il messaggio di benvenuto occupa lo spazio libero e resta al
              // centro; i pulsanti stanno in basso, a portata di pollice.
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/images/logo_kickly.png',
                        width: 72,
                        height: 72,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(Icons.sports_soccer, size: 72),
                      ),
                      const SizedBox(height: 16),
                      Text('Ciao da Kickly!', style: textTheme.headlineMedium),
                      const SizedBox(height: 8),
                      Text(
                        'Organizza, gioca, vota, cresci.',
                        style: textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
              // `push` e non `go`: cosi' la freccia "indietro" delle due
              // schermate riporta qui.
              FilledButton(
                key: chiaveRegistrati,
                onPressed: () => context.push('/registrazione'),
                child: const Text('Registrati'),
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                key: chiaveAccedi,
                onPressed: () => context.push('/login'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                  foregroundColor: ColoriKickly.testo,
                  side: const BorderSide(color: ColoriKickly.bordo),
                  textStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: const Text('Accedi'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
