// Tema condiviso dell'app Kickly (KCK-194, aggiornato da KCK-272 e KCK-399).
//
// E' lo stile dei mock-up del RAD (§3.4.6, es. UI_6, UI_7, UI_LEG_1, UI_PAR_4):
// sfondo nero, card grigio scuro, accento lime #CAFF00 e pulsanti a pillola.
// Prima stava in lib/features/utenza/presentation/stile_mockup.dart (KCK-215)
// e lo usavano solo alcune schermate; ora vale per tutta l'app, cosi' non
// convivono due stili diversi.
//
// KCK-399 completa il tema: font Inter impacchettato nell'app, ColorScheme
// senza i colori di default di Material (viola e verde acqua), gerarchia dei
// titoli e stile di chip, dialoghi, snackbar e selettori di data e ora.
// L'impostazione riprende l'AppTheme del prototipo di renatomancino/kickly,
// con i colori e i nomi di questo progetto.
import 'package:flutter/material.dart';

/// Colori misurati sui mock-up del RAD (UI_7) e accento del team (#CAFF00).
abstract final class ColoriKickly {
  /// Sfondo delle schermate.
  static const sfondo = Color(0xFF0B0B0B);

  /// Sfondo delle card.
  static const card = Color(0xFF151517);

  /// Sfondo dei campi di testo.
  static const campo = Color(0xFF1E1E20);

  /// Superficie rialzata sopra le card: avatar, menu e fogli modali annidati.
  static const superficieAlta = Color(0xFF26262A);

  /// Bordi sottili di card e campi.
  static const bordo = Color(0xFF2A2A2D);

  /// Accento lime: pulsanti principali e link.
  static const accento = Color(0xFFCAFF00);

  /// Testo principale.
  static const testo = Color(0xFFF2F2F2);

  /// Testo secondario, etichette e suggerimenti.
  static const testoSecondario = Color(0xFF9A9AA0);

  /// Testo ancora piu' tenue: segnaposto dei campi, cosi' non sembrano gia'
  /// compilati (report del test del 06/12, C4).
  static const testoTenue = Color(0xFF707076);

  /// Errori.
  static const errore = Color(0xFFFF6B6B);
}

/// Costruisce il tema condiviso dell'app per mantenere coerenti le schermate.
abstract final class TemaKickly {
  /// Famiglia del font dell'interfaccia, dichiarata in `pubspec.yaml`.
  ///
  /// Inter e' impacchettato in `assets/fonts/` (licenza SIL OFL 1.1): e' il
  /// grotesk dei mock-up ed e' disponibile dal primo frame, senza rete.
  static const famigliaFont = 'Inter';

  /// Restituisce il tema scuro dei mock-up usato da tutte le rotte dell'app.
  static ThemeData crea() {
    // Tutti i ruoli del ColorScheme sono espliciti: quelli lasciati ai valori
    // di ColorScheme.dark() comparivano come viola (avatar della Player Card)
    // e verde acqua (chip selezionati), fuori palette (report 06/12, C13).
    const ColorScheme schema = ColorScheme.dark(
      primary: ColoriKickly.accento,
      onPrimary: Colors.black,
      primaryContainer: ColoriKickly.campo,
      onPrimaryContainer: ColoriKickly.testo,
      secondary: ColoriKickly.accento,
      onSecondary: Colors.black,
      secondaryContainer: ColoriKickly.accento,
      onSecondaryContainer: Colors.black,
      tertiary: ColoriKickly.accento,
      onTertiary: Colors.black,
      tertiaryContainer: ColoriKickly.campo,
      onTertiaryContainer: ColoriKickly.testo,
      surface: ColoriKickly.sfondo,
      onSurface: ColoriKickly.testo,
      onSurfaceVariant: ColoriKickly.testoSecondario,
      surfaceContainerLowest: ColoriKickly.sfondo,
      surfaceContainerLow: ColoriKickly.card,
      surfaceContainer: ColoriKickly.card,
      surfaceContainerHigh: ColoriKickly.campo,
      surfaceContainerHighest: ColoriKickly.superficieAlta,
      error: ColoriKickly.errore,
      onError: Colors.black,
      outline: ColoriKickly.bordo,
      outlineVariant: ColoriKickly.bordo,
      inverseSurface: ColoriKickly.testo,
      onInverseSurface: ColoriKickly.sfondo,
      inversePrimary: ColoriKickly.accento,
      surfaceTint: Colors.transparent,
    );
    final OutlineInputBorder bordoCampo = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: ColoriKickly.bordo),
    );
    final RoundedRectangleBorder formaCard = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: ColoriKickly.bordo),
    );

    return ThemeData(
      useMaterial3: true,
      // Anche a livello di tema, non solo nel textTheme: cosi' lo usano pure
      // i widget che costruiscono uno stile da zero (selettori, tooltip).
      fontFamily: famigliaFont,
      colorScheme: schema,
      scaffoldBackgroundColor: ColoriKickly.sfondo,
      appBarTheme: const AppBarTheme(
        backgroundColor: ColoriKickly.sfondo,
        foregroundColor: ColoriKickly.testo,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: famigliaFont,
          color: ColoriKickly.testo,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        shape: Border(bottom: BorderSide(color: ColoriKickly.bordo)),
      ),
      cardTheme: CardThemeData(
        color: ColoriKickly.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: formaCard,
      ),
      dividerTheme: const DividerThemeData(
        color: ColoriKickly.bordo,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ColoriKickly.campo,
        hintStyle: const TextStyle(color: ColoriKickly.testoTenue),
        border: bordoCampo,
        enabledBorder: bordoCampo,
        focusedBorder: bordoCampo.copyWith(
          borderSide: const BorderSide(color: ColoriKickly.accento),
        ),
        errorBorder: bordoCampo.copyWith(
          borderSide: const BorderSide(color: ColoriKickly.errore),
        ),
        focusedErrorBorder: bordoCampo.copyWith(
          borderSide: const BorderSide(color: ColoriKickly.errore),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: ColoriKickly.accento,
          foregroundColor: Colors.black,
          disabledBackgroundColor: ColoriKickly.accento.withValues(alpha: 0.5),
          minimumSize: const Size.fromHeight(52),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      // Come «Crea partita» e «Non ci sono» nei mock-up (UI_6, UI_PAR_4):
      // pillola con bordo grigio e testo chiaro.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ColoriKickly.testo,
          side: const BorderSide(color: ColoriKickly.bordo),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ColoriKickly.accento,
          disabledForegroundColor: ColoriKickly.accento.withValues(alpha: 0.6),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      // Chip a pillola: grigio quando non scelto, lime con testo nero quando
      // scelto, come i chip di FormLega (UI_LEG_2) e della Player Card (UI_4).
      chipTheme: ChipThemeData(
        backgroundColor: ColoriKickly.card,
        selectedColor: ColoriKickly.accento,
        showCheckmark: false,
        shape: const StadiumBorder(),
        // Bordo grigio solo sul chip non scelto: la pillola lime resta piena.
        side: WidgetStateBorderSide.resolveWith(
          (Set<WidgetState> stati) => stati.contains(WidgetState.selected)
              ? BorderSide.none
              : const BorderSide(color: ColoriKickly.bordo),
        ),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: WidgetStateColor.resolveWith(
            (Set<WidgetState> stati) => stati.contains(WidgetState.selected)
                ? Colors.black
                : ColoriKickly.testo,
          ),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: ColoriKickly.testo,
        textColor: ColoriKickly.testo,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: ColoriKickly.accento,
        linearTrackColor: ColoriKickly.campo,
        circularTrackColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: ColoriKickly.card,
        surfaceTintColor: Colors.transparent,
        shape: formaCard,
        titleTextStyle: const TextStyle(
          fontFamily: famigliaFont,
          color: ColoriKickly.testo,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        contentTextStyle: const TextStyle(
          fontFamily: famigliaFont,
          color: ColoriKickly.testoSecondario,
          fontSize: 15,
          height: 1.4,
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: ColoriKickly.card,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: ColoriKickly.campo,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ColoriKickly.bordo),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: ColoriKickly.superficieAlta,
        contentTextStyle: const TextStyle(
          fontFamily: famigliaFont,
          color: ColoriKickly.testo,
          fontSize: 14,
        ),
        actionTextColor: ColoriKickly.accento,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: ColoriKickly.bordo),
        ),
      ),
      // Selettori di data e ora (FormCreazionePartita, DashboardGestore):
      // card scura con il giorno e l'ora scelti in lime.
      datePickerTheme: DatePickerThemeData(
        backgroundColor: ColoriKickly.card,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: ColoriKickly.card,
        headerForegroundColor: ColoriKickly.testo,
        dividerColor: ColoriKickly.bordo,
        todayForegroundColor: const WidgetStatePropertyAll(
          ColoriKickly.accento,
        ),
        todayBorder: const BorderSide(color: ColoriKickly.accento),
        shape: formaCard,
      ),
      timePickerTheme: TimePickerThemeData(
        backgroundColor: ColoriKickly.card,
        // Ore o minuti in modifica in lime, l'altro campo in grigio: senza
        // questo i due riquadri sarebbero uguali.
        hourMinuteColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> stati) => stati.contains(WidgetState.selected)
              ? ColoriKickly.accento
              : ColoriKickly.campo,
        ),
        hourMinuteTextColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> stati) => stati.contains(WidgetState.selected)
              ? Colors.black
              : ColoriKickly.testo,
        ),
        // AM/PM (solo se il dispositivo forza le 12 ore): scelta in lime
        // come il resto, invece del colore di default di Material.
        dayPeriodColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> stati) => stati.contains(WidgetState.selected)
              ? ColoriKickly.accento
              : ColoriKickly.campo,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> stati) => stati.contains(WidgetState.selected)
              ? Colors.black
              : ColoriKickly.testo,
        ),
        dialBackgroundColor: ColoriKickly.campo,
        dialHandColor: ColoriKickly.accento,
        dayPeriodBorderSide: const BorderSide(color: ColoriKickly.bordo),
        shape: formaCard,
      ),
      // Titoli piu' marcati e con crenatura leggermente negativa, come nei
      // mock-up; i testi correnti restano grigi come prima di KCK-399.
      textTheme: const TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.8,
          height: 1.1,
        ),
        headlineMedium: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.6,
          height: 1.15,
        ),
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
        bodyLarge: TextStyle(color: ColoriKickly.testoSecondario, fontSize: 15),
        bodyMedium: TextStyle(color: ColoriKickly.testoSecondario),
        labelMedium: TextStyle(
          color: ColoriKickly.testoSecondario,
          fontSize: 12,
          letterSpacing: 1.2,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// Limita l'ingrandimento del testo di sistema tra 0,85 e 1,3.
  ///
  /// Oltre 1,3 le righe a larghezza fissa (barra inferiore, riepiloghi in due
  /// colonne) vanno a capo male; sotto 0,85 il testo diventa illeggibile.
  /// Resta comunque un ingrandimento utile per chi ne ha bisogno.
  static Widget limitaScalaTesto(BuildContext context, Widget? figlio) {
    final MediaQueryData media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(
        textScaler: media.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.3,
        ),
      ),
      child: figlio ?? const SizedBox.shrink(),
    );
  }
}
