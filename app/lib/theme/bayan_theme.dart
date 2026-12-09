import 'package:flutter/material.dart';

class BayanThemePreset {
  final String id;
  final String nameEn;
  final String nameAr;
  final Color bg;
  final Color surface;
  final Color card;
  final Color primary;
  final Color secondary;
  final Brightness brightness;

  const BayanThemePreset({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.bg,
    required this.surface,
    required this.card,
    required this.primary,
    required this.secondary,
    this.brightness = Brightness.dark,
  });
}

const List<BayanThemePreset> bayansThemes = [
  BayanThemePreset(
    id: 'carbon',
    nameEn: 'Carbon',
    nameAr: 'كربون',
    bg: Color(0xFF0F1115),
    surface: Color(0xFF181B22),
    card: Color(0xFF20242E),
    primary: Color(0xFF10B981),
    secondary: Color(0xFFF59E0B),
  ),
  BayanThemePreset(
    id: 'midnight',
    nameEn: 'Midnight',
    nameAr: 'منتصف الليل',
    bg: Color(0xFF0B1020),
    surface: Color(0xFF121933),
    card: Color(0xFF192244),
    primary: Color(0xFF38BDF8),
    secondary: Color(0xFFA78BFA),
  ),
  BayanThemePreset(
    id: 'emerald',
    nameEn: 'Emerald',
    nameAr: 'زمردي',
    bg: Color(0xFF091510),
    surface: Color(0xFF10221B),
    card: Color(0xFF163026),
    primary: Color(0xFF34D399),
    secondary: Color(0xFFFBBF24),
  ),
  BayanThemePreset(
    id: 'ocean',
    nameEn: 'Ocean',
    nameAr: 'محيطي',
    bg: Color(0xFF08141A),
    surface: Color(0xFF0F212B),
    card: Color(0xFF162E3B),
    primary: Color(0xFF06B6D4),
    secondary: Color(0xFFFB923C),
  ),
  BayanThemePreset(
    id: 'sand',
    nameEn: 'Sand (Light)',
    nameAr: 'رملي (فاتح)',
    bg: Color(0xFFF6F5F0),
    surface: Color(0xFFFFFFFF),
    card: Color(0xFFFFFFFF),
    primary: Color(0xFF059669),
    secondary: Color(0xFFD97706),
    brightness: Brightness.light,
  ),
];

class BayanTheme {
  static BayanThemePreset presetById(String id) {
    return bayansThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => bayansThemes.first,
    );
  }

  static ThemeData fromPreset(BayanThemePreset preset) {
    final isDark = preset.brightness == Brightness.dark;
    final scheme = ColorScheme(
      brightness: preset.brightness,
      primary: preset.primary,
      onPrimary: isDark ? Colors.black : Colors.white,
      secondary: preset.secondary,
      onSecondary: isDark ? Colors.black : Colors.white,
      error: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      onError: Colors.white,
      surface: preset.surface,
      onSurface: isDark ? const Color(0xFFF3F4F6) : const Color(0xFF111827),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: preset.bg,
      cardTheme: CardThemeData(
        color: preset.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: (isDark ? Colors.white : Colors.black).withOpacity(0.08),
          ),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: preset.bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: preset.surface,
        indicatorColor: preset.primary.withOpacity(0.20),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: preset.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: (isDark ? Colors.white : Colors.black).withOpacity(0.12),
          ),
        ),
      ),
    );
  }

  static ThemeData dark() => fromPreset(presetById('carbon'));
  static ThemeData light() => fromPreset(presetById('sand'));
}
