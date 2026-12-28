import 'package:flutter/material.dart';

/// Tokens do design system Navalha: grafite + dourado, Material 3.
class AppColors {
  static const Color grafite = Color(0xFF16181D);
  static const Color grafiteClaro = Color(0xFF22252D);
  static const Color dourado = Color(0xFFD4A017);
  static const Color ambar = Color(0xFFF2B33D);
  static const Color osso = Color(0xFFF4EFE6);
  static const Color cinza = Color(0xFF9AA0AE);
  static const Color sucesso = Color(0xFF3FA46A);
  static const Color erro = Color(0xFFE05252);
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
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.grafite,
    cardTheme: CardThemeData(
      color: AppColors.grafiteClaro,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: Color(0xFF2E323C)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.dourado,
        foregroundColor: AppColors.grafite,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
    ),
    textTheme: const TextTheme(
      headlineMedium:
          TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      titleLarge: TextStyle(fontWeight: FontWeight.w700),
      titleMedium: TextStyle(fontWeight: FontWeight.w600),
    ),
  );
}
