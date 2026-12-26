import 'package:flutter/material.dart';

/// App colors: near-black with a teal tint, electric blue accent, cyan and orange highlights.
class AppColors {
  static const bgTop = Color(0xFF070B0F);
  static const bgBottom = Color(0xFF0B1B21);
  static const blue = Color(0xFF0A9BFF);
  static const cyan = Color(0xFF35C8E0);
  static const sheet = Color(0xFF0F1519);
  static const text = Color(0xFFF8FAFC);
  static const muted = Color(0xFFA3A3A8);
  static const faint = Color(0xFF75757A);
  static const amber = Color(0xFFF5A623);
  static const red = Color(0xFFEF4444);

  static const accent = LinearGradient(
      colors: [blue, cyan], begin: Alignment.centerLeft, end: Alignment.centerRight);

  /// Translucent white used for glass fills and borders.
  static Color glass(double opacity) => Colors.white.withValues(alpha: opacity);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.blue,
    onPrimary: Colors.white,
    secondary: AppColors.cyan,
    surface: AppColors.sheet,
    onSurface: AppColors.text,
    error: AppColors.red,
    outline: Color(0x2EFFFFFF),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: AppColors.glass(0.18)),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.transparent, // the app background shows through
    fontFamily: 'Inter',
    dividerColor: AppColors.glass(0.12),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      centerTitle: false,
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
          color: AppColors.text, fontWeight: FontWeight.w700, letterSpacing: -0.5),
      titleMedium: TextStyle(color: AppColors.text, fontWeight: FontWeight.w600),
      bodyMedium: TextStyle(color: AppColors.text),
      bodySmall: TextStyle(color: AppColors.muted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.glass(0.08),
      hintStyle: const TextStyle(color: AppColors.faint),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: AppColors.blue, width: 1.5)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.glass(0.08),
      selectedColor: AppColors.blue.withValues(alpha: 0.55),
      side: BorderSide(color: AppColors.glass(0.18)),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: const TextStyle(color: AppColors.text),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.blue),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.sheet,
      contentTextStyle: const TextStyle(color: AppColors.text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  );
}
