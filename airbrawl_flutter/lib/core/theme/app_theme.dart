// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// Bold arcade mascot palette tokens & Material 3 theme for AirBrawl.
///
/// Never uses pure black — always uses [outline] (`#1B1030`) for thick
/// comic outlines, bevel shadows, and sticker borders.
/// Font families `LilitaOne` (display) and `Nunito` (body) resolve to bundled
/// files in `assets/fonts/` once placed (see `ASSETS_NEEDED.md`), with clean
/// offline system fallbacks and ZERO runtime network font fetches.
class AppTheme {
  const AppTheme._();

  // --- Core palette tokens ---
  static const Color bgTop = Color(0xFF140B2E);
  static const Color bgBottom = Color(0xFF2A1458);
  static const Color bgSurface = Color(0xFF201244);
  static const Color bgCard = Color(0xFF261650);
  static const Color bgCardDark = Color(0xFF1C0F3B);

  static const Color outline = Color(0xFF1B1030);
  static const Color borderSubtle = Color(0xFF42297A);

  static const Color hotOrange = Color(0xFFFF7A1A);
  static const Color sunnyYellow = Color(0xFFFFD23F);
  static const Color punchRed = Color(0xFFE0283C);
  static const Color cyan = Color(0xFF2DE2E6);
  static const Color magenta = Color(0xFFFF3EA5);
  static const Color cream = Color(0xFFFFF6E5);
  static const Color creamMuted = Color(0xFFCBBDE0);
  static const Color successGreen = Color(0xFF39D98A);

  // Backwards-compatible aliases used by existing screens
  static const Color bgDeep = bgTop;
  static const Color heroOrange = hotOrange;
  static const Color heroGlow = sunnyYellow;
  static const Color villainPurple = Color(0xFF8A63D2);
  static const Color villainGlow = magenta;
  static const Color roarCyan = cyan;
  static const Color dangerRed = punchRed;
  static const Color textPrimary = cream;
  static const Color textMuted = creamMuted;

  static const String displayFontFamily = 'LilitaOne';
  static const String bodyFontFamily = 'Nunito';
  static const List<String> displayFallback = <String>[
    'Arial Rounded MT Bold',
    'Impact',
    'sans-serif',
  ];
  static const List<String> bodyFallback = <String>[
    'Segoe UI',
    'Roboto',
    'sans-serif',
  ];

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: <Color>[bgTop, bgBottom],
  );

  static TextStyle displayTitle({
    double size = 34,
    Color color = cream,
    double letterSpacing = 1.2,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontFamilyFallback: displayFallback,
      fontSize: size,
      fontWeight: FontWeight.w900,
      letterSpacing: letterSpacing,
      color: color,
      height: 1.05,
    );
  }

  static TextStyle bodyStyle({
    double size = 14,
    Color color = cream,
    FontWeight weight = FontWeight.w700,
  }) {
    return TextStyle(
      fontFamily: bodyFontFamily,
      fontFamilyFallback: bodyFallback,
      fontSize: size,
      fontWeight: weight,
      color: color,
    );
  }

  static ThemeData get darkNeon {
    final baseText = ThemeData.dark(useMaterial3: true).textTheme.apply(
      fontFamily: bodyFontFamily,
      fontFamilyFallback: bodyFallback,
      bodyColor: cream,
      displayColor: cream,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgTop,
      fontFamily: bodyFontFamily,
      colorScheme: const ColorScheme.dark(
        primary: hotOrange,
        secondary: cyan,
        tertiary: magenta,
        surface: bgSurface,
        error: punchRed,
        onPrimary: outline,
        onSecondary: outline,
        onSurface: cream,
      ),
      textTheme: baseText,
      appBarTheme: AppBarTheme(
        backgroundColor: bgTop,
        foregroundColor: cream,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: displayTitle(size: 22, color: sunnyYellow),
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: outline, width: 3.0),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: hotOrange,
          foregroundColor: outline,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: outline, width: 3.0),
          ),
          textStyle: displayTitle(size: 16, color: outline, letterSpacing: 1.0),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: cyan,
          backgroundColor: bgCardDark,
          side: const BorderSide(color: outline, width: 2.5),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: displayTitle(size: 13, color: cyan, letterSpacing: 0.8),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: sunnyYellow,
        thumbColor: hotOrange,
        inactiveTrackColor: outline,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: bgCard,
        contentTextStyle: bodyStyle(size: 13, color: cream),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: outline, width: 2.5),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
