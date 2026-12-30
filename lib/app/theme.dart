import 'package:flutter/material.dart';

import '../core/models/enums.dart';

/// Resolved visual styling for a single tile, derived from its [ColorRole] and
/// the active [AppThemeMode]. Colour is always paired with a border so it is
/// never the *only* signal (spec accessibility requirement).
class TileColors {
  const TileColors({
    required this.background,
    required this.foreground,
    required this.border,
  });

  final Color background;
  final Color foreground;
  final Color border;
}

/// Central design tokens and theme construction for SpeakEasy.
class AppTheme {
  AppTheme._();

  // Brand / canvas tokens (spec design system).
  static const Color accent = Color(0xFFFF881F);
  static const Color darkCanvas = Color(0xFF11151B);
  static const Color darkSurface = Color(0xFF1B222C);
  static const Color darkText = Color(0xFFF5F7FA);

  // Pastel tile backgrounds (dark text on light pastel).
  static const Color pronounGreen = Color(0xFFD5EBCB);
  static const Color actionBlue = Color(0xFFC8DEF5);
  static const Color nounYellow = Color(0xFFFFF0C9);
  static const Color descriptorPurple = Color(0xFFE4D8F5);
  static const Color urgentPink = Color(0xFFF8CCCC);

  static const Color tileInk = Color(0xFF1C2430);

  static const double tileRadius = 16;
  static const double chipRadius = 12;
  static const double gridGap = 10;

  /// Builds the [ThemeData] for a given mode. For [AppThemeMode.system] the
  /// caller decides dark/light via platform brightness; this returns the dark
  /// variant as the app's canonical look.
  static ThemeData themeFor(AppThemeMode mode, {Brightness? platformBrightness}) {
    switch (mode) {
      case AppThemeMode.light:
        return _light();
      case AppThemeMode.highContrast:
        return _highContrast();
      case AppThemeMode.monochrome:
        return _monochrome();
      case AppThemeMode.dark:
        return _dark();
      case AppThemeMode.system:
        return platformBrightness == Brightness.light ? _light() : _dark();
    }
  }

  static ThemeData _base(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      visualDensity: VisualDensity.standard,
      // The spec forbids automatic animation; use instant page transitions on
      // every platform so navigation never moves or flashes.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _NoTransitionsBuilder(),
          TargetPlatform.iOS: _NoTransitionsBuilder(),
          TargetPlatform.macOS: _NoTransitionsBuilder(),
          TargetPlatform.windows: _NoTransitionsBuilder(),
          TargetPlatform.linux: _NoTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 24,
          fontWeight: FontWeight.w600,
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: scheme.surface,
        selectedIconTheme: IconThemeData(color: scheme.onPrimary),
        indicatorColor: scheme.primary,
        selectedLabelTextStyle: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: scheme.onSurface.withValues(alpha: 0.7),
          fontSize: 13,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surface,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.9 : 0.2),
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(fontSize: 13, color: scheme.onSurface, fontWeight: FontWeight.w500),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(72, 56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tileRadius),
          ),
          textStyle: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w600),
        titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
        bodyLarge: TextStyle(fontSize: 18),
      ),
    );
  }

  static ThemeData _dark() {
    final scheme = const ColorScheme.dark(
      brightness: Brightness.dark,
      primary: accent,
      onPrimary: Color(0xFF221200),
      secondary: accent,
      surface: darkSurface,
      onSurface: darkText,
      error: Color(0xFFFFB4AB),
    ).copyWith(surfaceContainerHighest: darkCanvas);
    return _base(scheme);
  }

  static ThemeData _light() {
    final scheme = const ColorScheme.light(
      brightness: Brightness.light,
      primary: Color(0xFFBE5A00),
      onPrimary: Colors.white,
      secondary: Color(0xFFBE5A00),
      surface: Color(0xFFFBFAF7),
      onSurface: Color(0xFF1C2430),
    );
    return _base(scheme);
  }

  static ThemeData _highContrast() {
    final scheme = const ColorScheme.dark(
      brightness: Brightness.dark,
      primary: Color(0xFFFFD200),
      onPrimary: Colors.black,
      secondary: Color(0xFFFFD200),
      surface: Colors.black,
      onSurface: Colors.white,
      error: Color(0xFFFF6B6B),
    );
    return _base(scheme);
  }

  static ThemeData _monochrome() {
    final scheme = const ColorScheme.light(
      brightness: Brightness.light,
      primary: Color(0xFF222222),
      onPrimary: Colors.white,
      secondary: Color(0xFF444444),
      surface: Color(0xFFFFFFFF),
      onSurface: Color(0xFF111111),
    );
    return _base(scheme);
  }

  /// Returns tile colours for the given role under [mode].
  static TileColors tileColors(ColorRole role, AppThemeMode mode) {
    if (mode == AppThemeMode.monochrome) {
      // B&W / PECS style: white tiles, black ink, black border.
      return const TileColors(
        background: Colors.white,
        foreground: Colors.black,
        border: Colors.black,
      );
    }
    if (mode == AppThemeMode.highContrast) {
      // Pure black tiles with a bright, role-distinct border.
      final border = switch (role) {
        ColorRole.pronoun => const Color(0xFF6EE36E),
        ColorRole.action => const Color(0xFF6EB6FF),
        ColorRole.noun => const Color(0xFFFFD200),
        ColorRole.descriptor => const Color(0xFFD08BFF),
        ColorRole.urgent => const Color(0xFFFF6B6B),
        ColorRole.category => Colors.white,
        ColorRole.neutral => Colors.white,
      };
      return TileColors(
        background: Colors.black,
        foreground: Colors.white,
        border: border,
      );
    }

    final bg = switch (role) {
      ColorRole.pronoun => pronounGreen,
      ColorRole.action => actionBlue,
      ColorRole.noun => nounYellow,
      ColorRole.descriptor => descriptorPurple,
      ColorRole.urgent => urgentPink,
      ColorRole.category =>
        mode == AppThemeMode.light ? const Color(0xFFEDEFF3) : darkCanvas,
      ColorRole.neutral =>
        mode == AppThemeMode.light ? const Color(0xFFF0F1F4) : const Color(0xFF232C38),
    };
    final isCategoryOnDark =
        role == ColorRole.category && mode != AppThemeMode.light;
    final isNeutralOnDark =
        role == ColorRole.neutral && mode != AppThemeMode.light;
    return TileColors(
      background: bg,
      foreground: (isCategoryOnDark || isNeutralOnDark) ? darkText : tileInk,
      border: _darken(bg, 0.18),
    );
  }

  static Color _darken(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0)).toColor();
  }
}

/// A page transition that performs no animation (spec: no automatic animation,
/// reduced-motion friendly).
class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      child;
}
