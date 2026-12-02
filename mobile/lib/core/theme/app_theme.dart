import 'package:flutter/material.dart';

/// Palette from `design_guidelines.json` / `frontend/tailwind.config.js`.
class AppColors {
  AppColors._();

  static const saffron = Color(0xFFFF9933);
  static const saffronLight = Color(0xFFFFB366);
  static const saffronDark = Color(0xFFCC7000);

  static const maroon = Color(0xFF800000);
  static const maroonLight = Color(0xFFA52A2A);
  static const maroonDark = Color(0xFF500000);

  static const gold = Color(0xFFFFD700);
  static const goldDark = Color(0xFFB8860B);

  static const cream = Color(0xFFFFFDD0);
  static const parchment = Color(0xFFFFFAF0);
  static const textPrimary = Color(0xFF2D2424);
  static const textSecondary = Color(0xFF5D5454);
  static const border = Color(0xFFE6DCCA);

  static const cosmicBg = Color(0xFF0F172A);
  static const cosmicSurface = Color(0xFF1E293B);
  static const cosmicAccent = Color(0xFF818CF8);

  static const success = Color(0xFF2E7D32);
  static const danger = Color(0xFFC62828);

  static const saffronGradient = LinearGradient(
    colors: [saffron, saffronDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

class AppTheme {
  AppTheme._();

  /// Cinzel/Manrope are the web fonts. They are not bundled (to keep the
  /// repo free of binary font files); the serif fallback keeps the
  /// "inscription" feel for headings. Add the TTFs under `assets/fonts` and
  /// set these to 'Cinzel' / 'Manrope' to match the web exactly.
  static const headingFont = 'serif';
  static const String? bodyFont = null;

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.saffron,
      primary: AppColors.saffron,
      onPrimary: Colors.white,
      secondary: AppColors.maroon,
      onSecondary: Colors.white,
      tertiary: AppColors.gold,
      surface: AppColors.parchment,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
    );

    const headingStyle = TextStyle(
      fontFamily: headingFont,
      color: AppColors.maroon,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.4,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: AppColors.parchment,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.parchment,
        foregroundColor: AppColors.maroon,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: headingFont,
          color: AppColors.maroon,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      textTheme: const TextTheme(
        headlineLarge: headingStyle,
        headlineMedium: headingStyle,
        headlineSmall: headingStyle,
        titleLarge: headingStyle,
        titleMedium: TextStyle(
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        bodyMedium: TextStyle(color: AppColors.textPrimary, height: 1.4),
        bodySmall: TextStyle(color: AppColors.textSecondary),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.saffron,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.maroon,
          minimumSize: const Size(64, 48),
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.saffron, width: 2),
        ),
      ),
      chipTheme: const ChipThemeData(
        backgroundColor: AppColors.cream,
        side: BorderSide(color: AppColors.border),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.saffron.withValues(alpha: 0.18),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? AppColors.saffronDark
                : AppColors.textSecondary,
          ),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
