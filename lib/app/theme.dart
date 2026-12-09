import 'package:material_ui/material_ui.dart';

/// Fixed retro-modern accent presets (unaffected by device wallpaper colors).
enum MemoirAccent {
  tangerine('Signal Tangerine', Color(0xFFFF5A1F), Color(0xFFFF6B35)),
  marigold('Electric Marigold', Color(0xFFE59A00), Color(0xFFFFB703)),
  mint('Phosphor Mint', Color(0xFF0E9F75), Color(0xFF12B886)),
  cobalt('Cobalt Tape', Color(0xFF2563EB), Color(0xFF3B82F6)),
  crimson('Retro Crimson', Color(0xFFE11D48), Color(0xFFF43F5E)),
  violet('Acid Violet', Color(0xFF7C3AED), Color(0xFF8B5CF6));

  final String label;
  final Color lightColor;
  final Color darkColor;

  const MemoirAccent(this.label, this.lightColor, this.darkColor);

  Color resolve(Brightness brightness) =>
      brightness == Brightness.dark ? darkColor : lightColor;
}

/// Minimal retro-tech background pattern options.
enum MemoirBackgroundEffect {
  dots('Dot Matrix'),
  grid('Fine Grid'),
  scanlines('Scanlines'),
  none('Clean');

  final String label;

  const MemoirBackgroundEffect(this.label);
}

/// Core architectural design tokens for Memoir's modern-minimal retro theme.
abstract final class MemoirTokens {
  static const String monoFont = 'RobotoMono';

  // Light — Warm Paper
  static const Color lightCanvas = Color(0xFFF4F1EA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightRecessed = Color(0xFFECE8DE);
  static const Color lightBorder = Color(0xFFD8D3C8);
  static const Color lightInk = Color(0xFF141518);
  static const Color lightMuted = Color(0xFF626570);

  // Dark — Matte Charcoal
  static const Color darkCanvas = Color(0xFF121316);
  static const Color darkSurface = Color(0xFF1A1C21);
  static const Color darkRecessed = Color(0xFF0E0F12);
  static const Color darkBorder = Color(0xFF2C2F38);
  static const Color darkInk = Color(0xFFF2EFE9);
  static const Color darkMuted = Color(0xFF9CA0AB);

  // Semantic accents
  static const Color mintSuccess = Color(0xFF12B886);
  static const Color warningAmber = Color(0xFFF59E0B);
  static const Color errorRed = Color(0xFFEF4444);

  static const double cardRadius = 10;
  static const double controlRadius = 8;
}

ThemeData _buildTheme({
  required Brightness brightness,
  required MemoirAccent accent,
}) {
  final bool isDark = brightness == Brightness.dark;
  final Color canvas =
      isDark ? MemoirTokens.darkCanvas : MemoirTokens.lightCanvas;
  final Color surface =
      isDark ? MemoirTokens.darkSurface : MemoirTokens.lightSurface;
  final Color recessed =
      isDark ? MemoirTokens.darkRecessed : MemoirTokens.lightRecessed;
  final Color border =
      isDark ? MemoirTokens.darkBorder : MemoirTokens.lightBorder;
  final Color ink = isDark ? MemoirTokens.darkInk : MemoirTokens.lightInk;
  final Color muted = isDark ? MemoirTokens.darkMuted : MemoirTokens.lightMuted;
  final Color primary = accent.resolve(brightness);
  final Color onPrimary =
      ThemeData.estimateBrightnessForColor(primary) == Brightness.dark
          ? Colors.white
          : const Color(0xFF141518);

  final ColorScheme scheme = ColorScheme(
    brightness: brightness,
    primary: primary,
    onPrimary: onPrimary,
    primaryContainer: primary.withValues(alpha: 0.16),
    onPrimaryContainer: primary,
    secondary: MemoirTokens.mintSuccess,
    onSecondary: const Color(0xFF0E0F12),
    secondaryContainer: MemoirTokens.mintSuccess.withValues(alpha: 0.16),
    onSecondaryContainer: MemoirTokens.mintSuccess,
    tertiary: primary,
    onTertiary: onPrimary,
    error: MemoirTokens.errorRed,
    onError: Colors.white,
    errorContainer: MemoirTokens.errorRed.withValues(alpha: 0.16),
    onErrorContainer: MemoirTokens.errorRed,
    surface: surface,
    onSurface: ink,
    onSurfaceVariant: muted,
    outline: muted.withValues(alpha: 0.55),
    outlineVariant: border,
    surfaceContainerLowest: recessed,
    surfaceContainerLow: surface,
    surfaceContainer: surface,
    surfaceContainerHigh: recessed,
    surfaceContainerHighest: border,
    inverseSurface: ink,
    onInverseSurface: canvas,
    inversePrimary: primary,
    shadow: Colors.black,
    scrim: Colors.black,
  );

  final TextTheme textTheme = TextTheme(
    bodySmall: TextStyle(color: ink, fontSize: 12, height: 1.35),
    bodyMedium: TextStyle(color: ink, fontSize: 14, height: 1.4),
    bodyLarge: TextStyle(color: ink, fontSize: 16, height: 1.4),
    labelSmall: TextStyle(
      color: muted,
      fontFamily: MemoirTokens.monoFont,
      fontSize: 11,
      letterSpacing: 0.6,
      fontWeight: FontWeight.w500,
    ),
    labelMedium: TextStyle(
      color: muted,
      fontFamily: MemoirTokens.monoFont,
      fontSize: 12,
      letterSpacing: 0.5,
      fontWeight: FontWeight.w500,
    ),
    labelLarge: TextStyle(
      color: ink,
      fontSize: 14,
      fontWeight: FontWeight.w600,
    ),
    titleSmall: TextStyle(
      color: ink,
      fontSize: 17,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.2,
    ),
    titleMedium: TextStyle(
      color: ink,
      fontSize: 19,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.3,
    ),
    titleLarge: TextStyle(
      color: ink,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.5,
    ),
  );

  final RoundedRectangleBorder cardShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(MemoirTokens.cardRadius),
    side: BorderSide(color: border, width: 1),
  );

  final RoundedRectangleBorder controlShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: canvas,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: textTheme.titleMedium,
      shape: Border(bottom: BorderSide(color: border, width: 1)),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: cardShape,
    ),
    dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: recessed,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      hintStyle: textTheme.bodyMedium?.copyWith(color: muted),
      labelStyle: textTheme.bodyMedium?.copyWith(color: muted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        borderSide: BorderSide(color: border, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        borderSide: BorderSide(color: border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        borderSide: BorderSide(color: primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        borderSide: const BorderSide(color: MemoirTokens.errorRed, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
        borderSide: const BorderSide(color: MemoirTokens.errorRed, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return border;
          }
          return primary;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return muted;
          }
          return onPrimary;
        }),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        ),
        shape: WidgetStatePropertyAll(controlShape),
        textStyle: WidgetStatePropertyAll(
          textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(surface),
        foregroundColor: WidgetStatePropertyAll(ink),
        side: WidgetStatePropertyAll(BorderSide(color: border, width: 1)),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        ),
        shape: WidgetStatePropertyAll(controlShape),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        foregroundColor: WidgetStatePropertyAll(primary),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        ),
        shape: WidgetStatePropertyAll(controlShape),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        foregroundColor: WidgetStatePropertyAll(ink),
        shape: WidgetStatePropertyAll(controlShape),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 0,
      highlightElevation: 0,
      backgroundColor: primary,
      foregroundColor: onPrimary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: ink.withValues(alpha: 0.25), width: 1),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: surface,
      selectedColor: primary.withValues(alpha: 0.18),
      checkmarkColor: primary,
      labelStyle: textTheme.labelMedium!.copyWith(
        color: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected) ? primary : ink,
        ),
        fontWeight: FontWeight.w600,
      ),
      secondaryLabelStyle: textTheme.labelMedium?.copyWith(
        color: primary,
        fontWeight: FontWeight.w700,
      ),
      side: WidgetStateBorderSide.resolveWith((states) {
        return BorderSide(
          color: states.contains(WidgetState.selected) ? primary : border,
          width: 1,
        );
      }),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(MemoirTokens.controlRadius),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      showCheckmark: false,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    searchBarTheme: SearchBarThemeData(
      elevation: const WidgetStatePropertyAll(0),
      backgroundColor: WidgetStatePropertyAll(surface),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      side: WidgetStatePropertyAll(BorderSide(color: border, width: 1)),
      shape: WidgetStatePropertyAll(controlShape),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      ),
      hintStyle: WidgetStatePropertyAll(
        textTheme.bodyMedium?.copyWith(color: muted),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      modalElevation: 0,
      dragHandleColor: border,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
        side: BorderSide(color: border, width: 1),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: cardShape,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      position: PopupMenuPosition.under,
      shape: cardShape,
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      titleTextStyle: textTheme.bodyLarge?.copyWith(
        fontWeight: FontWeight.w600,
      ),
      subtitleTextStyle: textTheme.bodySmall?.copyWith(color: muted),
      iconColor: ink,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return onPrimary;
        return muted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return primary;
        return recessed;
      }),
      trackOutlineColor: WidgetStatePropertyAll(border),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ink,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      contentTextStyle: textTheme.bodyMedium?.copyWith(color: canvas),
      closeIconColor: canvas,
      shape: controlShape,
      showCloseIcon: true,
    ),
  );
}

/// Builds Light theme for [accent].
ThemeData lightThemeFor(MemoirAccent accent) =>
    _buildTheme(brightness: Brightness.light, accent: accent);

/// Builds Dark theme for [accent].
ThemeData darkThemeFor(MemoirAccent accent) =>
    _buildTheme(brightness: Brightness.dark, accent: accent);

/// Default Light theme (Signal Tangerine) — also used in widget tests.
final ThemeData lightTheme = lightThemeFor(MemoirAccent.tangerine);

/// Default Dark theme (Signal Tangerine) — also used in widget tests.
final ThemeData darkTheme = darkThemeFor(MemoirAccent.tangerine);
