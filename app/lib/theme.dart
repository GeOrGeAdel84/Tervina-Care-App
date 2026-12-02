import 'package:flutter/material.dart';
import 'config/brand.dart';

class AppTheme {
  static ThemeData light() => _base(Brightness.light);
  static ThemeData dark() => _base(Brightness.dark);

  static ThemeData _base(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: Brand.primary,
      brightness: b,
      primary: dark ? const Color(0xFF8CC4FF) : Brand.primary,
      secondary: Brand.medicalBlue,
      error: Brand.heartRed,
      surface: dark ? const Color(0xFF101B2E) : Colors.white,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark ? const Color(0xFF0A1424) : const Color(0xFFF7FAFE),
      fontFamily: 'Tajawal',
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? const Color(0xFF0A1424) : Colors.white,
        foregroundColor: dark ? Colors.white : Brand.navy,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: dark ? const Color(0xFF16233A) : Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: Brand.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontFamily: 'Tajawal', fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: dark ? const Color(0xFF8CC4FF) : Brand.primary,
          side: BorderSide(color: dark ? const Color(0xFF5F8FC4) : Brand.primary.withValues(alpha: .5)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? const Color(0xFF16233A) : Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    );
  }
}
