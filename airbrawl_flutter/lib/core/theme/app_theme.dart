// Serverpod's Flutter packages still build on package:flutter/material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Neon night-city visual palette and Material 3 dark theme for AirBrawl.
class AppTheme {
  const AppTheme._();

  static const Color bgDeep = Color(0xFF070816);
  static const Color bgSurface = Color(0xFF10132A);
  static const Color bgCard = Color(0xFF161A38);
  static const Color borderSubtle = Color(0xFF28305E);

  static const Color heroOrange = Color(0xFFFF6D1F);
  static const Color heroGlow = Color(0xFFFFA24C);
  static const Color villainPurple = Color(0xFF9B5CFF);
  static const Color villainGlow = Color(0xFFC599FF);
  static const Color roarCyan = Color(0xFF29E3FF);
  static const Color dangerRed = Color(0xFFFF3864);
  static const Color successGreen = Color(0xFF39FF88);
  static const Color textPrimary = Color(0xFFF3F6FF);
  static const Color textMuted = Color(0xFF9AA3C7);

  static ThemeData get darkNeon {
    final baseText = ThemeData.dark(useMaterial3: true).textTheme;
    final textTheme = GoogleFonts.spaceGroteskTextTheme(baseText).apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDeep,
      colorScheme: const ColorScheme.dark(
        primary: heroOrange,
        secondary: roarCyan,
        tertiary: villainPurple,
        surface: bgSurface,
        error: dangerRed,
        onPrimary: Colors.black,
        onSecondary: Colors.black,
        onSurface: textPrimary,
      ),
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: bgDeep.withValues(alpha: 0.92),
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: GoogleFonts.orbitron(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
          letterSpacing: 1.5,
        ),
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: heroOrange,
          foregroundColor: Colors.black,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.orbitron(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.0,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: roarCyan,
          side: const BorderSide(color: roarCyan, width: 1.2),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      sliderTheme: const SliderThemeData(
        activeTrackColor: roarCyan,
        thumbColor: roarCyan,
        inactiveTrackColor: borderSubtle,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: bgCard,
        contentTextStyle: const TextStyle(color: textPrimary),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: roarCyan, width: 1),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  static TextStyle displayTitle({double size = 34, Color color = textPrimary}) {
    return GoogleFonts.orbitron(
      fontSize: size,
      fontWeight: FontWeight.w900,
      letterSpacing: 2.2,
      color: color,
    );
  }
}
