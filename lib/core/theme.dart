import 'package:material_ui/material_ui.dart';

/// Colour tokens from BRAND.md (light theme only).
class Brand {
  const Brand._();
  static const cream = Color(0xFFFFF8EE);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceAlt = Color(0xFFF6EBDD);
  static const ink = Color(0xFF2B1D14);
  static const inkMuted = Color(0xFF6E5A4B);
  static const line = Color(0xFFE7D8C6);
  static const primary = Color(0xFF8A3B12);
  static const primaryPressed = Color(0xFF6B2D0D);
  static const accent = Color(0xFFE0A030);
  static const accentSoft = Color(0xFFFBE9C2);
  static const sage = Color(0xFF5F7F5B);
  static const sageSoft = Color(0xFFE3EEDF);
  static const danger = Color(0xFFB3261E);
  static const dangerSoft = Color(0xFFFBE4E2);

  // Radius
  static const double rCard = 16;
  static const double rControl = 12;
  static const double rPill = 999;

  // Shadow: 0 2px 12px rgba(43,29,20,0.08)
  static const shadow = [
    BoxShadow(color: Color(0x142B1D14), blurRadius: 12, offset: Offset(0, 2)),
  ];

  static const motion = Duration(milliseconds: 200);
  static const stampDrop = Duration(milliseconds: 350);
}

/// Typography helpers: Fraunces for display, Nunito Sans for UI, JetBrains Mono for codes.
/// The three fonts are bundled as assets (variable fonts, OFL), so the app works offline.
TextStyle _font(String family, FontWeight w, {double? size, double? height, Color? color, double? letterSpacing}) => TextStyle(
      fontFamily: family,
      fontWeight: w,
      fontVariations: [FontVariation.weight(w.value.toDouble())],
      fontSize: size,
      height: height,
      color: color,
      letterSpacing: letterSpacing,
    );

class Type {
  const Type._();

  static TextStyle display({double size = 32, double height = 38 / 32, Color color = Brand.ink, FontWeight w = FontWeight.w700}) =>
      _font('Fraunces', w, size: size, height: height, color: color);

  static TextStyle title({Color color = Brand.ink}) => display(size: 24, height: 30 / 24, color: color, w: FontWeight.w600);

  static TextStyle section({Color color = Brand.ink}) => display(size: 18, height: 24 / 18, color: color, w: FontWeight.w600);

  static TextStyle body({Color color = Brand.ink, FontWeight w = FontWeight.w400, double size = 16}) =>
      _font('NunitoSans', w, size: size, height: 24 / 16, color: color);

  static TextStyle caption({Color color = Brand.inkMuted, FontWeight w = FontWeight.w600}) =>
      _font('NunitoSans', w, size: 13, height: 18 / 13, color: color);

  static TextStyle label({Color color = Brand.ink, double size = 16}) =>
      _font('NunitoSans', FontWeight.w700, size: size, color: color);

  static TextStyle code({Color color = Brand.ink, double size = 28}) =>
      _font('JetBrainsMono', FontWeight.w600, size: size, height: 32 / 28, letterSpacing: size * 0.12, color: color);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.primary,
    brightness: Brightness.light,
  ).copyWith(
    primary: Brand.primary,
    onPrimary: Colors.white,
    primaryContainer: Brand.accentSoft,
    onPrimaryContainer: Brand.ink,
    secondary: Brand.sage,
    onSecondary: Colors.white,
    secondaryContainer: Brand.sageSoft,
    onSecondaryContainer: Brand.ink,
    tertiary: Brand.accent,
    onTertiary: Brand.ink,
    surface: Brand.surface,
    onSurface: Brand.ink,
    onSurfaceVariant: Brand.inkMuted,
    surfaceContainerLowest: Brand.surface,
    surfaceContainerLow: Brand.cream,
    surfaceContainer: Brand.surfaceAlt,
    surfaceContainerHigh: Brand.surfaceAlt,
    surfaceContainerHighest: Brand.surfaceAlt,
    outline: Brand.line,
    outlineVariant: Brand.line,
    error: Brand.danger,
    onError: Colors.white,
    errorContainer: Brand.dangerSoft,
    onErrorContainer: Brand.danger,
  );

  final base = ThemeData(useMaterial3: true, colorScheme: scheme);
  final textTheme = base.textTheme.apply(
    fontFamily: 'NunitoSans',
    bodyColor: Brand.ink,
    displayColor: Brand.ink,
  );

  final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.rControl));
  const minSize = Size.fromHeight(48);

  return base.copyWith(
    scaffoldBackgroundColor: Brand.cream,
    textTheme: textTheme,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: Brand.cream,
      foregroundColor: Brand.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: Type.section(),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minSize,
        shape: controlShape,
        backgroundColor: Brand.primary,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Brand.line,
        disabledForegroundColor: Brand.inkMuted,
        textStyle: Type.label(),
      ).copyWith(
        backgroundColor: WidgetStateProperty.resolveWith((s) {
          if (s.contains(WidgetState.disabled)) return Brand.line;
          if (s.contains(WidgetState.pressed)) return Brand.primaryPressed;
          return Brand.primary;
        }),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minSize,
        shape: controlShape,
        foregroundColor: Brand.primary,
        side: const BorderSide(color: Brand.primary, width: 1.5),
        textStyle: Type.label(),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(44, 44),
        foregroundColor: Brand.primary,
        shape: controlShape,
        textStyle: Type.label(),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Brand.surfaceAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: Type.body(color: Brand.inkMuted),
      labelStyle: Type.body(color: Brand.inkMuted),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Brand.rControl), borderSide: const BorderSide(color: Brand.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Brand.rControl), borderSide: const BorderSide(color: Brand.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Brand.rControl), borderSide: const BorderSide(color: Brand.primary, width: 2)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Brand.surface,
      indicatorColor: Brand.accentSoft,
      height: 68,
      surfaceTintColor: Colors.transparent,
      shadowColor: Brand.ink,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (s) => Type.caption(color: s.contains(WidgetState.selected) ? Brand.primary : Brand.inkMuted, w: FontWeight.w700),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? Brand.primary : Brand.inkMuted, size: 24),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Brand.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Brand.rCard))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Brand.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Brand.rCard)),
      titleTextStyle: Type.section(),
    ),
    dividerTheme: const DividerThemeData(color: Brand.line, thickness: 1, space: 1),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Brand.ink,
      behavior: SnackBarBehavior.floating,
      contentTextStyle: Type.body(color: Colors.white),
      shape: controlShape,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : Brand.inkMuted),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Brand.primary : Brand.line),
    ),
  );
}
