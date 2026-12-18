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
    id: 'royal',
    nameEn: 'Royal',
    nameAr: 'ملكي',
    bg: Color(0xFF0E0A1A),
    surface: Color(0xFF171127),
    card: Color(0xFF211A38),
    primary: Color(0xFFA78BFA),
    secondary: Color(0xFFF472B6),
  ),
  BayanThemePreset(
    id: 'sunset',
    nameEn: 'Sunset',
    nameAr: 'غروب',
    bg: Color(0xFF150E0C),
    surface: Color(0xFF211613),
    card: Color(0xFF2E1D18),
    primary: Color(0xFFFB923C),
    secondary: Color(0xFFF43F5E),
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

/// Semantic status colors (success / warning / danger / info) that adapt to
/// the active theme preset's brightness instead of hardcoding raw
/// [Colors.green] / [Colors.red] / [Colors.orange] everywhere. Fetch with
/// `BayanSemanticColors.of(context)` from any widget.
class BayanSemanticColors extends ThemeExtension<BayanSemanticColors> {
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  const BayanSemanticColors({
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
  });

  static const _dark = BayanSemanticColors(
    success: Color(0xFF34D399),
    warning: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    info: Color(0xFF60A5FA),
  );

  static const _light = BayanSemanticColors(
    success: Color(0xFF059669),
    warning: Color(0xFFD97706),
    danger: Color(0xFFDC2626),
    info: Color(0xFF2563EB),
  );

  static BayanSemanticColors of(BuildContext context) =>
      Theme.of(context).extension<BayanSemanticColors>() ?? _dark;

  /// Fallback palette for the rare case where a [Color] is needed before a
  /// [BuildContext] is available (e.g. building plain data in a provider).
  /// Prefer [of] whenever a context is in scope.
  static const BayanSemanticColors fallback = _dark;

  @override
  BayanSemanticColors copyWith({
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
  }) {
    return BayanSemanticColors(
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
    );
  }

  @override
  BayanSemanticColors lerp(ThemeExtension<BayanSemanticColors>? other, double t) {
    if (other is! BayanSemanticColors) return this;
    return BayanSemanticColors(
      success: Color.lerp(success, other.success, t) ?? success,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      info: Color.lerp(info, other.info, t) ?? info,
    );
  }
}

class BayanTheme {
  static BayanThemePreset presetById(String id) {
    return bayansThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => bayansThemes.first,
    );
  }

  static ThemeData fromPreset(BayanThemePreset preset) {
    final isDark = preset.brightness == Brightness.dark;
    final onSurface = isDark ? const Color(0xFFF3F4F6) : const Color(0xFF111827);
    final hairline = (isDark ? Colors.white : Colors.black).withValues(alpha: 0.08);
    final scheme = ColorScheme(
      brightness: preset.brightness,
      primary: preset.primary,
      onPrimary: isDark ? Colors.black : Colors.white,
      secondary: preset.secondary,
      onSecondary: isDark ? Colors.black : Colors.white,
      error: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
      onError: Colors.white,
      surface: preset.surface,
      onSurface: onSurface,
    );

    final roundedShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: preset.bg,
      visualDensity: VisualDensity.standard,
      textTheme: const TextTheme(
        headlineLarge: TextStyle(fontWeight: FontWeight.w800),
        headlineMedium: TextStyle(fontWeight: FontWeight.w800),
        headlineSmall: TextStyle(fontWeight: FontWeight.w700),
        titleLarge: TextStyle(fontWeight: FontWeight.w700),
        titleMedium: TextStyle(fontWeight: FontWeight.w600),
        titleSmall: TextStyle(fontWeight: FontWeight.w600),
        labelLarge: TextStyle(fontWeight: FontWeight.w600),
      ),
      cardTheme: CardThemeData(
        color: preset.card,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: hairline),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: preset.bg,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: onSurface,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: preset.surface,
        indicatorColor: preset.primary.withValues(alpha: 0.22),
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: preset.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.12),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: preset.primary, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: roundedShape,
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: roundedShape,
          side: BorderSide(color: preset.primary.withValues(alpha: 0.45)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: roundedShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        side: BorderSide(color: hairline),
        selectedColor: preset.primary.withValues(alpha: 0.22),
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? preset.primary.withValues(alpha: 0.22)
                : Colors.transparent,
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF2B303B) : const Color(0xFF1F2937),
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w600,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: preset.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: hairline, space: 1),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: preset.primary,
        foregroundColor: isDark ? Colors.black : Colors.white,
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        extendedTextStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
      extensions: [
        isDark ? BayanSemanticColors._dark : BayanSemanticColors._light,
      ],
    );
  }

  static ThemeData dark() => fromPreset(presetById('carbon'));
  static ThemeData light() => fromPreset(presetById('sand'));
}
