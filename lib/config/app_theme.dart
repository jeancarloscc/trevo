import 'package:flutter/material.dart';

/// Spacing scale used across the app.
abstract final class Spacing {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
}

/// Fixed-width digits, so numbers line up in columns and grids.
const tabularFigures = [FontFeature.tabularFigures()];

// The primary color is a neutral ink: the only accent on screen is the color
// of the selected lottery.
final lightTheme = _buildTheme(
  background: const Color(0xFFF8F9FA),
  scheme: const ColorScheme.light(
    primary: Color(0xFF111827),
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: Color(0xFF111827),
    onSurfaceVariant: Color(0xFF4B5563),
    surfaceContainerHighest: Color(0xFFEEF0F3),
    outline: Color(0xFF6B7280),
    outlineVariant: Color(0xFFE5E7EB),
    error: Color(0xFFB3261E),
  ),
);

final darkTheme = _buildTheme(
  background: const Color(0xFF0F1214),
  scheme: const ColorScheme.dark(
    primary: Color(0xFFF3F4F6),
    onPrimary: Color(0xFF0F1214),
    surface: Color(0xFF171B1F),
    onSurface: Color(0xFFF3F4F6),
    onSurfaceVariant: Color(0xFFA7B0BA),
    surfaceContainerHighest: Color(0xFF242A30),
    outline: Color(0xFF7D8792),
    outlineVariant: Color(0xFF2A3036),
    error: Color(0xFFF2B8B5),
  ),
);

ThemeData _buildTheme({
  required Color background,
  required ColorScheme scheme,
}) {
  final hairline = BorderSide(color: scheme.outlineVariant);
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: background,
    appBarTheme: AppBarThemeData(
      backgroundColor: background,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      shape: Border(bottom: hairline),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: hairline,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: hairline,
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(64, 48),
        shape: buttonShape,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.surfaceContainerHighest,
      elevation: 0,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Shifts a lottery color just enough to be visible on [scheme]'s surface
/// (3:1, the WCAG minimum for non-text elements).
Color accentFor(Color color, ColorScheme scheme) {
  final target = scheme.brightness == Brightness.light
      ? Colors.black
      : Colors.white;
  var accent = color;
  while (contrastRatio(accent, scheme.surface) < 3) {
    accent = Color.lerp(accent, target, 0.05)!;
  }
  return accent;
}

double contrastRatio(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
}
