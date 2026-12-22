import 'package:flutter/material.dart';

class AppColors {
  static const navy          = Color(0xFF0D2137);
  static const blue          = Color(0xFF1A56DB);
  static const blueLight     = Color(0xFFE8EFFD);
  static const bgPage        = Color(0xFFF5F7FA);
  static const bgCard        = Color(0xFFFFFFFF);
  static const bgDivider     = Color(0xFFEEF0F4);
  static const bgPageDark    = Color(0xFF0A0F1A);
  static const bgCardDark    = Color(0xFF111827);
  static const bgDividerDark = Color(0xFF1F2937);
  static const textDark      = Color(0xFF0D2137);
  static const textMid       = Color(0xFF4B5563);
  static const textLight     = Color(0xFF9CA3AF);
  static const red           = Color(0xFFE53935);
  static const green         = Color(0xFF2E7D32);
  static const orange        = Color(0xFFF57C00);
  static const purple        = Color(0xFF6A1B9A);
  static const teal          = Color(0xFF00695C);
  static const indigo        = Color(0xFF283593);
  static const success       = Color(0xFF22C55E);
  static const error         = Color(0xFFEF4444);
  static const warning       = Color(0xFFF59E0B);
}

// ── Theme-aware color helper — use this in all widgets ─────────────────────
extension ThemeColors on BuildContext {
  bool   get isDark     => Theme.of(this).brightness == Brightness.dark;
  Color  get cardBg     => isDark ? AppColors.bgCardDark    : AppColors.bgCard;
  Color  get pageBg     => isDark ? AppColors.bgPageDark    : AppColors.bgPage;
  Color  get divider    => isDark ? AppColors.bgDividerDark : AppColors.bgDivider;
  Color  get textPrimary=> isDark ? Colors.white            : AppColors.textDark;
  Color  get textSecond => isDark ? const Color(0xFF9CA3AF) : AppColors.textMid;
  Color  get textHint   => isDark ? const Color(0xFF6B7280) : AppColors.textLight;
}

class AppTheme {
  // ── Light ──────────────────────────────────────────────────────────────────
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.bgPage,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      primary: AppColors.blue,
      surface: AppColors.bgCard,
      brightness: Brightness.light,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.navy,
      foregroundColor: Colors.white,
      elevation: 0,
      titleTextStyle: TextStyle(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: AppColors.bgCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.bgDivider, width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgCard,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.bgDivider)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.bgDivider)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.blue, width: 1.5)),
      hintStyle: const TextStyle(color: AppColors.textLight, fontSize: 14),
    ),
    dividerTheme: const DividerThemeData(
        color: AppColors.bgDivider, thickness: 1, space: 1),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        elevation: 4),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
          fontSize: 28, fontWeight: FontWeight.w700,
          color: AppColors.textDark, letterSpacing: -0.5),
      titleLarge: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w600, color: AppColors.textDark),
      titleMedium: TextStyle(
          fontSize: 15, fontWeight: FontWeight.w500, color: AppColors.textDark),
      bodyLarge:  TextStyle(fontSize: 15, color: AppColors.textMid),
      bodyMedium: TextStyle(fontSize: 13, color: AppColors.textMid),
      bodySmall:  TextStyle(fontSize: 11, color: AppColors.textLight),
    ),
  );

  // ── Dark ───────────────────────────────────────────────────────────────────
  static ThemeData get dark => ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.bgPageDark,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      primary: AppColors.blue,
      surface: AppColors.bgCardDark,
      brightness: Brightness.dark,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF060E1A),
      foregroundColor: Colors.white,
      elevation: 0,
      titleTextStyle: TextStyle(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: AppColors.bgCardDark,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.bgDividerDark, width: 1),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.bgCardDark,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.bgDividerDark)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.bgDividerDark)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.blue, width: 1.5)),
      hintStyle: const TextStyle(color: AppColors.textLight, fontSize: 14),
    ),
    dividerTheme: const DividerThemeData(
        color: AppColors.bgDividerDark, thickness: 1, space: 1),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.blue,
        foregroundColor: Colors.white,
        elevation: 4),
    textTheme: const TextTheme(
      headlineLarge: TextStyle(
          fontSize: 28, fontWeight: FontWeight.w700,
          color: Colors.white, letterSpacing: -0.5),
      titleLarge: TextStyle(
          fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
      titleMedium: TextStyle(
          fontSize: 15, fontWeight: FontWeight.w500, color: Colors.white),
      bodyLarge:  TextStyle(fontSize: 15, color: Color(0xFFD1D5DB)),
      bodyMedium: TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
      bodySmall:  TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
    ),
  );
}