import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Brand palette. Warmer and more saturated than the web app's cream look:
/// marigold → sindoor gradients, deep temple maroon and gold accents on a
/// soft warm-white canvas.
class AppColors {
  AppColors._();

  // Marigold / saffron
  static const saffron = Color(0xFFFF7A1A);
  static const saffronLight = Color(0xFFFFB25B);
  static const saffronDark = Color(0xFFD9530B);

  // Sindoor (vermilion) – the "hot" end of the brand gradient
  static const sindoor = Color(0xFFE63E2E);

  // Temple maroon
  static const maroon = Color(0xFF7A1024);
  static const maroonLight = Color(0xFFA3283C);
  static const maroonDark = Color(0xFF3E0812);

  // Gold
  static const gold = Color(0xFFFFC53D);
  static const goldDark = Color(0xFFB7791F);

  // Accents for category tiles
  static const lotus = Color(0xFFE84A8A);
  static const peacock = Color(0xFF0E9F9A);
  static const indigo = Color(0xFF5B4CDB);
  static const leaf = Color(0xFF2E9E5B);

  // Surfaces and text
  static const canvas = Color(0xFFFFF7F0);
  static const cream = Color(0xFFFFF1E2);
  static const parchment = canvas;
  static const surface = Colors.white;
  static const textPrimary = Color(0xFF231511);
  static const textSecondary = Color(0xFF7A6A62);
  static const border = Color(0xFFF1E3D6);

  // Night sky (astrology)
  static const cosmicBg = Color(0xFF1A1035);
  static const cosmicSurface = Color(0xFF2A1C52);
  static const cosmicAccent = Color(0xFFA78BFA);

  static const success = Color(0xFF1F9D55);
  static const danger = Color(0xFFD93025);

  static const saffronGradient = LinearGradient(
    colors: [saffronLight, saffron, sindoor],
    stops: [0, 0.45, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const templeGradient = LinearGradient(
    colors: [maroonLight, maroon, maroonDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const cosmicGradient = LinearGradient(
    colors: [Color(0xFF3B1F7A), cosmicBg, Color(0xFF0D0820)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const goldGradient = LinearGradient(
    colors: [Color(0xFFFFE08A), gold, goldDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Soft, warm-tinted elevation used instead of grey borders.
  static List<BoxShadow> softShadow([Color tint = saffronDark]) => [
    BoxShadow(
      color: tint.withValues(alpha: 0.10),
      blurRadius: 24,
      offset: const Offset(0, 10),
    ),
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.04),
      blurRadius: 6,
      offset: const Offset(0, 2),
    ),
  ];
}

class AppTheme {
  AppTheme._();

  /// Serif used only for the brand wordmark and hero titles. Falls back to
  /// the platform serif (New York / Noto Serif); no font files are bundled.
  static const headingFont = 'serif';

  /// Body text uses the platform font (San Francisco on iOS, Roboto on
  /// Android), which is what makes screens feel native.
  static const String? bodyFont = null;

  static const radius = 20.0;

  static const brandTitle = TextStyle(
    fontFamily: headingFont,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.saffron,
      primary: AppColors.saffron,
      onPrimary: Colors.white,
      secondary: AppColors.maroon,
      onSecondary: Colors.white,
      tertiary: AppColors.gold,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
    );

    const title = TextStyle(
      color: AppColors.textPrimary,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.4,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: bodyFont,
      scaffoldBackgroundColor: AppColors.canvas,
      splashFactory: InkSparkle.splashFactory,
      // iOS-style slide transitions with swipe-back on every platform.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      cupertinoOverrideTheme: const CupertinoThemeData(
        primaryColor: AppColors.saffron,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.canvas,
        surfaceTintColor: Colors.transparent,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
        titleTextStyle: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w700,
        ),
      ),
      textTheme: const TextTheme(
        displaySmall: title,
        headlineLarge: title,
        headlineMedium: title,
        headlineSmall: title,
        titleLarge: TextStyle(
          color: AppColors.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        bodyMedium: TextStyle(color: AppColors.textPrimary, height: 1.4),
        bodySmall: TextStyle(color: AppColors.textSecondary),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shadowColor: AppColors.saffronDark.withValues(alpha: 0.15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: const BorderSide(color: AppColors.border, width: 0.6),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.saffronDark,
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.saffron,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          backgroundColor: Colors.white,
          minimumSize: const Size(64, 52),
          side: const BorderSide(color: AppColors.border, width: 1.2),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.saffronDark,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 16,
        ),
        prefixIconColor: AppColors.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.saffron, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.white,
        selectedColor: AppColors.saffron,
        secondarySelectedColor: AppColors.saffron,
        checkmarkColor: Colors.white,
        labelStyle: const TextStyle(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
        shape: const StadiumBorder(),
        side: const BorderSide(color: AppColors.border),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: AppColors.saffron.withValues(alpha: 0.18),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.textPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 0.8,
      ),
    );
  }
}
