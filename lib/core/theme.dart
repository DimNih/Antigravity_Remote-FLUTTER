import 'package:material_ui/material_ui.dart';

/// Industrial Carbon & Signal Orange palette inspired by Teenage Engineering,
/// Dieter Rams / Braun, and warm Swiss editorial print.
/// Strictly flat matte surfaces, 1px hairline borders, zero green, zero gradients.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.brand,
    required this.running,
    required this.success,
    required this.warning,
    required this.amber,
    required this.danger,
    required this.codeBg,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color accent;
  final Color brand;
  final Color running;
  final Color success;
  final Color warning;
  final Color amber;
  final Color danger;
  final Color codeBg;

  static const AppPalette dark = AppPalette(
    canvas: Color(0xFF0E0E10),          // Warm matte carbon
    surface: Color(0xFF161619),         // Flat graphite card
    surfaceElevated: Color(0xFF1E1E22), // Raised slate panel
    border: Color(0xFF2A2A30),          // Crisp hairline rule
    borderStrong: Color(0xFF3E3E46),
    textPrimary: Color(0xFFF4F4F5),     // Off-white zinc
    textSecondary: Color(0xFFD4D4D8),
    textMuted: Color(0xFF8E8E98),
    accent: Color(0xFFFF5A1F),          // International Signal Orange
    brand: Color(0xFF27272A),           // Brushed dark zinc
    running: Color(0xFF38BDF8),         // Technical steel cyan
    success: Color(0xFF60A5FA),         // Matte steel blue (no green)
    warning: Color(0xFFFBBF24),         // Industrial amber
    amber: Color(0xFFF5C542),
    danger: Color(0xFFF43F5E),          // Matte vermilion
    codeBg: Color(0xFF111114),
  );

  static const AppPalette light = AppPalette(
    canvas: Color(0xFFF4F3EF),          // Warm Swiss archival paper
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEAE8E1),
    border: Color(0xFFD8D5CB),
    borderStrong: Color(0xFFBCB8AC),
    textPrimary: Color(0xFF141413),     // Espresso charcoal ink
    textSecondary: Color(0xFF3A3A36),
    textMuted: Color(0xFF6D6B63),
    accent: Color(0xFFE04810),          // Matte Signal Orange
    brand: Color(0xFF1C1C1A),           // Solid ink block
    running: Color(0xFF0284C7),
    success: Color(0xFF2563EB),         // Crisp cobalt blue (no green)
    warning: Color(0xFFB45309),
    amber: Color(0xFFEAB308),
    danger: Color(0xFFDC2626),
    codeBg: Color(0xFFECEAE3),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accent,
    Color? brand,
    Color? running,
    Color? success,
    Color? warning,
    Color? amber,
    Color? danger,
    Color? codeBg,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      accent: accent ?? this.accent,
      brand: brand ?? this.brand,
      running: running ?? this.running,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      amber: amber ?? this.amber,
      danger: danger ?? this.danger,
      codeBg: codeBg ?? this.codeBg,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      brand: Color.lerp(brand, other.brand, t)!,
      running: Color.lerp(running, other.running, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      amber: Color.lerp(amber, other.amber, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      codeBg: Color.lerp(codeBg, other.codeBg, t)!,
    );
  }
}

extension AppPaletteX on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}

class AppTheme {
  static const TextStyle monoStyle = TextStyle(
    fontFamily: 'monospace',
    fontSize: 12,
    height: 1.45,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static ThemeData buildDark() => _build(Brightness.dark, AppPalette.dark);

  static ThemeData buildLight() => _build(Brightness.light, AppPalette.light);

  static ThemeData _build(Brightness brightness, AppPalette p) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: p.accent,
      onPrimary: Colors.white,
      secondary: p.success,
      onSecondary: Colors.white,
      error: p.danger,
      onError: Colors.white,
      surface: p.surface,
      onSurface: p.textPrimary,
      outline: p.border,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: p.canvas,
      canvasColor: p.canvas,
      dividerColor: p.border,
      extensions: [p],
      appBarTheme: AppBarTheme(
        backgroundColor: p.canvas,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: p.textPrimary,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: p.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: p.border, width: 1),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surface,
        selectedColor: p.accent.withValues(alpha: 0.14),
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        labelStyle: TextStyle(
          color: p.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        secondaryLabelStyle: TextStyle(
          color: p.accent,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        checkmarkColor: p.accent,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        hintStyle: TextStyle(color: p.textMuted, fontSize: 13.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: p.accent, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 64,
        indicatorColor: p.accent.withValues(alpha: 0.16),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? p.accent : p.textMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 21,
            color: selected ? p.accent : p.textMuted,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accent.withValues(alpha: 0.16),
        selectedIconTheme: IconThemeData(color: p.accent, size: 21),
        unselectedIconTheme: IconThemeData(color: p.textMuted, size: 21),
        selectedLabelTextStyle: TextStyle(
          color: p.accent,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: p.textMuted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: p.border),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.surfaceElevated,
        contentTextStyle: TextStyle(color: p.textPrimary, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: p.borderStrong),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
