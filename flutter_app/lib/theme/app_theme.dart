import 'package:flutter/material.dart';

class AppTheme {
  static const List<Color> teamColors = [
    Color(0xFF0B6B55),
    Color(0xFF1F4E8C),
    Color(0xFF8A4B00),
    Color(0xFF7A288A),
    Color(0xFFA12A2A),
    Color(0xFF0E7490),
    Color(0xFF4D7C0F),
    Color(0xFFB45309),
  ];

  static ThemeData build(String id) {
    switch (id) {
      case 'oscuro':
        return _fromSeed(
          seed: const Color(0xFF52C9A2),
          brightness: Brightness.dark,
          scaffoldBg: const Color(0xFF111615),
          cardBg: const Color(0xFF1A2220),
        );
      case 'contraste':
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFFFD60A),
            onPrimary: Colors.black,
            secondary: Color(0xFF4CC9F0),
            surface: Color(0xFF0E0E0E),
            onSurface: Colors.white,
          ),
          scaffoldBackgroundColor: Colors.black,
          cardTheme: CardThemeData(
            color: const Color(0xFF121212),
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFFFD60A), width: 1.5),
            ),
          ),
        );
      case 'claro':
        return _fromSeed(
          seed: const Color(0xFF0B6B55),
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF5F6F2),
          cardBg: Colors.white,
        );
      case 'sepia':
      default:
        return _fromSeed(
          seed: const Color(0xFF6B4423),
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF4EDE0),
          cardBg: const Color(0xFFFBF7EE),
        );
    }
  }

  static ThemeData _fromSeed({
    required Color seed,
    required Brightness brightness,
    required Color scaffoldBg,
    required Color cardBg,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: brightness,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }
}
