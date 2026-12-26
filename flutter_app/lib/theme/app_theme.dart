import 'package:flutter/material.dart';

class AppThemeMeta {
  final String id;
  final String name;
  final String subtitle;
  final Color previewBg;
  final Color previewAccent;
  final bool isMinimalInk;
  final bool isModernGrad;

  const AppThemeMeta({
    required this.id,
    required this.name,
    required this.subtitle,
    required this.previewBg,
    required this.previewAccent,
    this.isMinimalInk = false,
    this.isModernGrad = false,
  });
}

class AppTheme {
  static const List<Color> teamColors = [
    Color(0xFF5B4BDB),
    Color(0xFF1EB980),
    Color(0xFFEC6B56),
    Color(0xFFE5B54F),
    Color(0xFF1F4E8C),
    Color(0xFF7A288A),
    Color(0xFF0E7490),
    Color(0xFF4D7C0F),
  ];

  static const Map<String, ({String name, Color color})> accents = {
    'indigo': (name: 'Índigo', color: Color(0xFF5B4BDB)),
    'verde': (name: 'Verde', color: Color(0xFF0B6B55)),
    'azul': (name: 'Azul', color: Color(0xFF1F4E8C)),
    'coral': (name: 'Coral', color: Color(0xFFE8634B)),
    'morado': (name: 'Morado', color: Color(0xFF7A288A)),
    'ambar': (name: 'Ámbar', color: Color(0xFFB45309)),
    'cian': (name: 'Cian', color: Color(0xFF0E7490)),
    'grafito': (name: 'Grafito', color: Color(0xFF334155)),
  };

  static const List<AppThemeMeta> allThemes = [
    AppThemeMeta(
      id: 'moderno',
      name: 'Moderno (Analytics)',
      subtitle: 'Degradado índigo, tarjetas suaves y gráficos limpios',
      previewBg: Color(0xFFF3F3FA),
      previewAccent: Color(0xFF5B4BDB),
      isModernGrad: true,
    ),
    AppThemeMeta(
      id: 'tinta',
      name: 'Cuaderno Tinta',
      subtitle: 'Minimalista blanco y negro editorial de alto enfoque',
      previewBg: Color(0xFFFFFFFF),
      previewAccent: Color(0xFF18181B),
      isMinimalInk: true,
    ),
    AppThemeMeta(
      id: 'sepia',
      name: 'Papel sepia',
      subtitle: 'Cálido, como un cuaderno de clase',
      previewBg: Color(0xFFF4EDE0),
      previewAccent: Color(0xFF6B4423),
    ),
    AppThemeMeta(
      id: 'claro',
      name: 'Claro clásico',
      subtitle: 'Fondo claro con color de acento personalizable',
      previewBg: Color(0xFFF5F6F2),
      previewAccent: Color(0xFF0B6B55),
    ),
    AppThemeMeta(
      id: 'oscuro',
      name: 'Oscuro',
      subtitle: 'Descanso visual nocturno con acento personalizable',
      previewBg: Color(0xFF111615),
      previewAccent: Color(0xFF52C9A2),
    ),
    AppThemeMeta(
      id: 'contraste',
      name: 'Alto contraste',
      subtitle: 'Amarillo sobre negro, máxima legibilidad',
      previewBg: Color(0xFF000000),
      previewAccent: Color(0xFFFFD60A),
    ),
    AppThemeMeta(
      id: 'matrix',
      name: 'Matrix',
      subtitle: 'Verde fósforo sobre negro',
      previewBg: Color(0xFF040A05),
      previewAccent: Color(0xFF22C55E),
    ),
    AppThemeMeta(
      id: 'bladerunner',
      name: 'Blade Runner',
      subtitle: 'Neón naranja y cian nocturno',
      previewBg: Color(0xFF0C1220),
      previewAccent: Color(0xFFF97316),
    ),
    AppThemeMeta(
      id: 'ambar',
      name: 'Terminal ámbar',
      subtitle: 'Monitor retro de los 80',
      previewBg: Color(0xFF120C04),
      previewAccent: Color(0xFFF59E0B),
    ),
    AppThemeMeta(
      id: 'synthwave',
      name: 'Synthwave',
      subtitle: 'Magenta y cian sobre púrpura',
      previewBg: Color(0xFF160B2B),
      previewAccent: Color(0xFFEC4899),
    ),
  ];

  static bool isMinimalInk(String id) => id == 'tinta';
  static bool isModernGrad(String id) => id == 'moderno';

  static LinearGradient heroGradient(String id, ColorScheme cs) {
    if (id == 'moderno') {
      return LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          cs.primary,
          Color.lerp(cs.primary, const Color(0xFF312E81), 0.45)!,
        ],
      );
    }
    if (id == 'tinta') {
      return const LinearGradient(
        colors: [Color(0xFF18181B), Color(0xFF27272A)],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [cs.primary, cs.primary.withValues(alpha: 0.85)],
    );
  }

  static ThemeData build(String id, {String accentKey = 'indigo'}) {
    final accentColor = accents[accentKey]?.color ?? const Color(0xFF5B4BDB);
    switch (id) {
      case 'moderno':
        return _fromSeed(
          seed: accentColor,
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF4F4FB),
          cardBg: Colors.white,
          radius: 20,
          borderColor: const Color(0xFFE6E6F2),
        );
      case 'tinta':
        return ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          colorScheme: const ColorScheme.light(
            primary: Color(0xFF18181B),
            onPrimary: Colors.white,
            primaryContainer: Color(0xFFF4F4F5),
            onPrimaryContainer: Color(0xFF18181B),
            secondary: Color(0xFF3F3F46),
            onSecondary: Colors.white,
            secondaryContainer: Color(0xFFE4E4E7),
            onSecondaryContainer: Color(0xFF18181B),
            surface: Colors.white,
            onSurface: Color(0xFF18181B),
            surfaceContainerHighest: Color(0xFFF4F4F5),
            outlineVariant: Color(0xFFD4D4D8),
            error: Color(0xFFB91C1C),
            errorContainer: Color(0xFFFEE2E2),
            onErrorContainer: Color(0xFF7F1D1D),
          ),
          scaffoldBackgroundColor: const Color(0xFFFAFAFA),
          appBarTheme: const AppBarTheme(
            backgroundColor: Color(0xFFFAFAFA),
            foregroundColor: Color(0xFF18181B),
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          cardTheme: CardThemeData(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: Color(0xFFD4D4D8), width: 1.1),
            ),
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFD4D4D8)),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        );
      case 'oscuro':
        return _fromSeed(
          seed: accentColor,
          brightness: Brightness.dark,
          scaffoldBg: const Color(0xFF111615),
          cardBg: const Color(0xFF1A2220),
          radius: 16,
        );
      case 'contraste':
        return _darkSpecial(
          bg: Colors.black,
          card: const Color(0xFF101010),
          primary: const Color(0xFFFFD60A),
          onPrimary: Colors.black,
          secondary: const Color(0xFF4CC9F0),
          border: const Color(0xFFFFD60A),
        );
      case 'matrix':
        return _darkSpecial(
          bg: const Color(0xFF040A05),
          card: const Color(0xFF0A160C),
          primary: const Color(0xFF22C55E),
          onPrimary: Colors.black,
          secondary: const Color(0xFF4ADE80),
          border: const Color(0xFF166534),
        );
      case 'bladerunner':
        return _darkSpecial(
          bg: const Color(0xFF0B1120),
          card: const Color(0xFF131D33),
          primary: const Color(0xFFF97316),
          onPrimary: Colors.black,
          secondary: const Color(0xFF22D3EE),
          border: const Color(0xFF1E3A5F),
        );
      case 'ambar':
        return _darkSpecial(
          bg: const Color(0xFF120C04),
          card: const Color(0xFF1E1508),
          primary: const Color(0xFFF59E0B),
          onPrimary: Colors.black,
          secondary: const Color(0xFFFBBF24),
          border: const Color(0xFF78350F),
        );
      case 'synthwave':
        return _darkSpecial(
          bg: const Color(0xFF160B2B),
          card: const Color(0xFF231342),
          primary: const Color(0xFFEC4899),
          onPrimary: Colors.white,
          secondary: const Color(0xFF22D3EE),
          border: const Color(0xFF581C87),
        );
      case 'claro':
        return _fromSeed(
          seed: accentColor,
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF5F6F2),
          cardBg: Colors.white,
          radius: 16,
        );
      case 'sepia':
      default:
        return _fromSeed(
          seed: const Color(0xFF6B4423),
          brightness: Brightness.light,
          scaffoldBg: const Color(0xFFF4EDE0),
          cardBg: const Color(0xFFFBF7EE),
          radius: 16,
        );
    }
  }

  static ThemeData _darkSpecial({
    required Color bg,
    required Color card,
    required Color primary,
    required Color onPrimary,
    required Color secondary,
    required Color border,
  }) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: primary,
        onPrimary: onPrimary,
        primaryContainer: primary.withValues(alpha: 0.22),
        onPrimaryContainer: primary,
        secondary: secondary,
        surface: card,
        onSurface: Colors.white,
        outlineVariant: border,
      ),
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }

  static ThemeData _fromSeed({
    required Color seed,
    required Brightness brightness,
    required Color scaffoldBg,
    required Color cardBg,
    double radius = 16,
    Color? borderColor,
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
          borderRadius: BorderRadius.circular(radius),
          side: BorderSide(color: borderColor ?? scheme.outlineVariant),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }
}
