import 'package:flutter/material.dart';

/// Dark frosted-glass palette: deep navy-to-plum backdrop, near-white text,
/// one high-contrast "ink" (white) for the selected pill and the main button.
class AppColors {
  static const bgTop = Color(0xFF06070C);
  static const bgMid = Color(0xFF0A0B12);
  static const bgBottom = Color(0xFF10111A);
  static const sheet = Color(0xFF14151E);
  static const text = Color(0xFFF5F6FA);
  static const muted = Color(0xFFA9AEC4);
  static const faint = Color(0xFF7A7F99);
  static const ink = Color(0xFFF5F6FA); // selected pill / main button fill
  static const onInk = Color(0xFF11121C); // text on [ink]
  static const green = Color(0xFF6FDC97);
  static const amber = Color(0xFFF7CC64);
  static const red = Color(0xFFFF7A8A);
  static const accent = Color(0xFF5CC9FB); // charts, progress, highlights (sky blue)

  /// Soft pastel strip used on the hero card and for budget progress.
  static const pastel = LinearGradient(
      colors: [Color(0xFF3DA5F5), Color(0xFF5CC9FB), Color(0xFF32D6B9)]);

  /// Translucent white for glass fills and hairlines.
  static Color glass(double opacity) => Colors.white.withValues(alpha: opacity);
}

ThemeData buildAppTheme() {
  const scheme = ColorScheme.dark(
    primary: AppColors.ink,
    onPrimary: AppColors.onInk,
    secondary: AppColors.accent,
    surface: AppColors.sheet,
    onSurface: AppColors.text,
    error: AppColors.red,
    outline: Color(0x1FFFFFFF),
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(22),
    borderSide: BorderSide(color: AppColors.glass(0.12)),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor:
        Colors.transparent, // the app background shows through
    fontFamily: 'PlusJakartaSans',
    dividerColor: AppColors.glass(0.08),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(
          color: AppColors.text,
          fontWeight: FontWeight.w400,
          letterSpacing: -0.8),
      titleMedium:
          TextStyle(color: AppColors.text, fontWeight: FontWeight.w500),
      bodyMedium: TextStyle(color: AppColors.text),
      bodySmall: TextStyle(color: AppColors.muted),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.glass(0.06),
      hintStyle: const TextStyle(color: AppColors.faint),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
          borderSide: BorderSide(color: AppColors.glass(0.5), width: 1.2)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
    ),
    progressIndicatorTheme:
        const ProgressIndicatorThemeData(color: AppColors.accent),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.sheet,
      actionTextColor: AppColors.accent, // Undo etc. stays readable on the dark bar
      contentTextStyle: const TextStyle(color: AppColors.text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
  );
}
