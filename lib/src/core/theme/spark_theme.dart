import 'package:flutter/material.dart';

/// Theme variants required for Spark accessibility.
enum SparkThemeVariant {
  light('Light', 'Bright background with deep midnight contrast'),
  dark('Dark', 'Low-glare midnight surfaces for comfort'),
  highContrast('High Contrast', 'Pure black and luminous yellow for low vision');

  const SparkThemeVariant(this.label, this.description);

  final String label;
  final String description;
}

/// Custom semantic color tokens exposed via [ThemeExtension].
@immutable
class SparkPalette extends ThemeExtension<SparkPalette> {
  const SparkPalette({
    required this.variant,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.primary,
    required this.onPrimary,
    required this.accent,
    required this.onAccent,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.safe,
    required this.caution,
    required this.danger,
    required this.onStatus,
    required this.isHighContrast,
  });

  final SparkThemeVariant variant;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color primary;
  final Color onPrimary;
  final Color accent;
  final Color onAccent;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;
  final Color safe;
  final Color caution;
  final Color danger;
  final Color onStatus;
  final bool isHighContrast;

  static const SparkPalette light = SparkPalette(
    variant: SparkThemeVariant.light,
    background: Color(0xFFF6F8FC),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEAF0FA),
    primary: Color(0xFF14213D),
    onPrimary: Color(0xFFFFFFFF),
    accent: Color(0xFF1D4ED8),
    onAccent: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF0B1324),
    textSecondary: Color(0xFF334155),
    border: Color(0xFFCBD5E1),
    safe: Color(0xFF15803D),
    caution: Color(0xFFB45309),
    danger: Color(0xFFB91C1C),
    onStatus: Color(0xFFFFFFFF),
    isHighContrast: false,
  );

  static const SparkPalette dark = SparkPalette(
    variant: SparkThemeVariant.dark,
    background: Color(0xFF090E1A),
    surface: Color(0xFF111A2E),
    surfaceElevated: Color(0xFF1A2742),
    primary: Color(0xFF93C5FD),
    onPrimary: Color(0xFF061224),
    accent: Color(0xFFFBBF24),
    onAccent: Color(0xFF141100),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFFCBD5E1),
    border: Color(0xFF2B3B5E),
    safe: Color(0xFF4ADE80),
    caution: Color(0xFFFBBF24),
    danger: Color(0xFFF87171),
    onStatus: Color(0xFF090E1A),
    isHighContrast: false,
  );

  static const SparkPalette highContrast = SparkPalette(
    variant: SparkThemeVariant.highContrast,
    background: Color(0xFF000000),
    surface: Color(0xFF000000),
    surfaceElevated: Color(0xFF121212),
    primary: Color(0xFFFFE600),
    onPrimary: Color(0xFF000000),
    accent: Color(0xFF00F0FF),
    onAccent: Color(0xFF000000),
    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFFFE600),
    border: Color(0xFFFFFFFF),
    safe: Color(0xFF00FF85),
    caution: Color(0xFFFFE600),
    danger: Color(0xFFFF4D4D),
    onStatus: Color(0xFF000000),
    isHighContrast: true,
  );

  static SparkPalette of(BuildContext context) {
    return Theme.of(context).extension<SparkPalette>() ?? SparkPalette.light;
  }

  @override
  SparkPalette copyWith({
    SparkThemeVariant? variant,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? primary,
    Color? onPrimary,
    Color? accent,
    Color? onAccent,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? safe,
    Color? caution,
    Color? danger,
    Color? onStatus,
    bool? isHighContrast,
  }) {
    return SparkPalette(
      variant: variant ?? this.variant,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      safe: safe ?? this.safe,
      caution: caution ?? this.caution,
      danger: danger ?? this.danger,
      onStatus: onStatus ?? this.onStatus,
      isHighContrast: isHighContrast ?? this.isHighContrast,
    );
  }

  @override
  SparkPalette lerp(covariant ThemeExtension<SparkPalette>? other, double t) {
    if (other is! SparkPalette) return this;
    return SparkPalette(
      variant: t < 0.5 ? variant : other.variant,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceElevated:
          Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
          surfaceElevated,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      border: Color.lerp(border, other.border, t) ?? border,
      safe: Color.lerp(safe, other.safe, t) ?? safe,
      caution: Color.lerp(caution, other.caution, t) ?? caution,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      onStatus: Color.lerp(onStatus, other.onStatus, t) ?? onStatus,
      isHighContrast: t < 0.5 ? isHighContrast : other.isHighContrast,
    );
  }
}

/// Builds accessible Material 3 themes for Spark.
class SparkTheme {
  const SparkTheme._();

  static ThemeData build(SparkThemeVariant variant) {
    final palette = switch (variant) {
      SparkThemeVariant.light => SparkPalette.light,
      SparkThemeVariant.dark => SparkPalette.dark,
      SparkThemeVariant.highContrast => SparkPalette.highContrast,
    };

    final brightness = variant == SparkThemeVariant.light
        ? Brightness.light
        : Brightness.dark;

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: palette.primary,
      onPrimary: palette.onPrimary,
      secondary: palette.accent,
      onSecondary: palette.onAccent,
      error: palette.danger,
      onError: palette.onStatus,
      surface: palette.surface,
      onSurface: palette.textPrimary,
      surfaceContainerHighest: palette.surfaceElevated,
      outline: palette.border,
    );

    final baseTextTheme = TextTheme(
      displaySmall: TextStyle(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 1.18,
        letterSpacing: -0.5,
        color: palette.textPrimary,
      ),
      headlineMedium: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.22,
        letterSpacing: -0.25,
        color: palette.textPrimary,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: palette.textPrimary,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        height: 1.28,
        color: palette.textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.32,
        color: palette.textPrimary,
      ),
      bodyLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w500,
        height: 1.45,
        color: palette.textPrimary,
      ),
      bodyMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: palette.textSecondary,
      ),
      labelLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.25,
        color: palette.textPrimary,
      ),
    );

    final borderWidth = palette.isHighContrast ? 2.0 : 1.0;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      textTheme: baseTextTheme,
      extensions: [palette],
      appBarTheme: AppBarTheme(
        backgroundColor: palette.background,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge,
        toolbarHeight: 72,
      ),
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: palette.border, width: borderWidth),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 64),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          backgroundColor: palette.primary,
          foregroundColor: palette.onPrimary,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 64),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
          foregroundColor: palette.textPrimary,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          side: BorderSide(
            color: palette.isHighContrast ? palette.primary : palette.border,
            width: palette.isHighContrast ? 2.0 : 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(64, 64),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          foregroundColor: palette.primary,
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(64, 64),
          iconSize: 28,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.onPrimary;
          return palette.textSecondary;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return palette.primary;
          return palette.surfaceElevated;
        }),
        trackOutlineColor: WidgetStatePropertyAll(palette.border),
      ),
      dividerTheme: DividerThemeData(
        color: palette.border,
        thickness: borderWidth,
      ),
    );
  }
}
