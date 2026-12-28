import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tokens do design system Navalha (redesign aprovado 28/12/2026):
/// grafite + dourado sofisticado, Bebas Neue nos títulos e
/// Manrope no corpo, Material 3 escuro.
class AppColors {
  static const Color grafite = Color(0xFF121317);
  static const Color grafiteClaro = Color(0xFF1D1F26);
  static const Color grafiteBorda = Color(0xFF2C2F3A);
  static const Color dourado = Color(0xFFC9A227);
  static const Color ambar = Color(0xFFF2B33D);
  static const Color osso = Color(0xFFF4EFE6);
  static const Color cinza = Color(0xFFA8A29A);
  static const Color sucesso = Color(0xFF4CAF7D);
  static const Color erro = Color(0xFFE5534B);
}

class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
}

class AppRadius {
  static const double sm = 10;
  static const double md = 16;
  static const double lg = 24;
}

ThemeData navalhaTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.dourado,
    brightness: Brightness.dark,
  ).copyWith(
    surface: AppColors.grafite,
    primary: AppColors.dourado,
    onPrimary: AppColors.grafite,
    secondary: AppColors.ambar,
    onSurface: AppColors.osso,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.grafite,
  );

  final texto = GoogleFonts.manropeTextTheme(base.textTheme).apply(
    bodyColor: AppColors.osso,
    displayColor: AppColors.osso,
  );

  return base.copyWith(
    textTheme: texto.copyWith(
      displayMedium: GoogleFonts.bebasNeue(
        fontSize: 44,
        height: 1.02,
        letterSpacing: 1.2,
        color: AppColors.osso,
      ),
      headlineMedium: GoogleFonts.bebasNeue(
        fontSize: 32,
        height: 1.05,
        letterSpacing: 1,
        color: AppColors.osso,
      ),
      headlineSmall: GoogleFonts.bebasNeue(
        fontSize: 26,
        letterSpacing: 0.8,
        color: AppColors.osso,
      ),
      titleLarge: texto.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      titleMedium: texto.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.grafite,
      foregroundColor: AppColors.osso,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: AppColors.grafiteClaro,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.grafiteBorda),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.dourado,
        foregroundColor: AppColors.grafite,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.osso,
        side: const BorderSide(color: AppColors.grafiteBorda),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.grafiteClaro,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.grafiteBorda),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.grafiteBorda),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.dourado, width: 1.6),
      ),
      labelStyle: const TextStyle(color: AppColors.cinza),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.grafiteClaro,
      selectedColor: AppColors.dourado,
      labelStyle: const TextStyle(color: AppColors.osso),
      side: const BorderSide(color: AppColors.grafiteBorda),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.grafiteClaro,
      indicatorColor: AppColors.dourado.withValues(alpha: 0.22),
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    ),
  );
}
