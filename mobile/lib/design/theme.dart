import 'package:flutter/material.dart';

import 'tokens.g.dart';

/// Brand colours that Material's [ColorScheme] has no slot for.
/// Read them with `context.josent`.
@immutable
class JosentColors extends ThemeExtension<JosentColors> {
  const JosentColors(this.palette);

  final JosentPalette palette;

  Color get gold => palette.gold;
  Color get onGold => palette.onGold;
  Color get goldDeep => palette.goldDeep;
  Color get goldFixed => palette.goldFixed;
  Color get success => palette.success;
  Color get successFixed => palette.successFixed;
  Color get danger => palette.danger;
  Color get dangerFixed => palette.dangerFixed;
  Color get inkMuted => palette.inkMuted;
  Color get card => palette.card;

  @override
  JosentColors copyWith({JosentPalette? palette}) => JosentColors(palette ?? this.palette);

  @override
  JosentColors lerp(ThemeExtension<JosentColors>? other, double t) =>
      other is JosentColors && t >= 0.5 ? other : this;
}

extension JosentThemeContext on BuildContext {
  JosentColors get josent => Theme.of(this).extension<JosentColors>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

/// A text style in a JOSENT font. Sets the variable font's weight axis
/// explicitly: Flutter does not map [FontWeight] to `wght` on its own.
TextStyle josentStyle({
  required double size,
  FontWeight weight = FontWeight.w400,
  double? height,
  double? letterSpacing,
  bool display = false,
  Color? color,
}) {
  return TextStyle(
    fontFamily: display ? JosentTokens.fontDisplay : JosentTokens.fontBody,
    fontSize: size,
    fontWeight: weight,
    fontVariations: [FontVariation.weight(weight.value.toDouble())],
    height: height,
    letterSpacing: letterSpacing,
    color: color,
  );
}

/// Returns [style] at another weight, keeping the variable axis in step.
TextStyle withWeight(TextStyle style, FontWeight weight) =>
    style.copyWith(fontWeight: weight, fontVariations: [FontVariation.weight(weight.value.toDouble())]);

abstract final class JosentTheme {
  static ThemeData light() => _build(Brightness.light, JosentTokens.light);
  static ThemeData dark() => _build(Brightness.dark, JosentTokens.dark);

  static TextTheme _textTheme(Color ink) {
    TextStyle s(double size, FontWeight w, double height, {bool display = false, double spacing = 0}) =>
        josentStyle(size: size, weight: w, height: height, display: display, letterSpacing: spacing, color: ink);
    return TextTheme(
      displayLarge: s(44, FontWeight.w800, 1.1, display: true, spacing: -0.5),
      displayMedium: s(36, FontWeight.w800, 1.12, display: true, spacing: -0.25),
      displaySmall: s(30, FontWeight.w700, 1.15, display: true),
      headlineLarge: s(28, FontWeight.w700, 1.2, display: true),
      headlineMedium: s(24, FontWeight.w700, 1.25, display: true),
      headlineSmall: s(20, FontWeight.w700, 1.3, display: true),
      titleLarge: s(18, FontWeight.w700, 1.3, display: true),
      titleMedium: s(16, FontWeight.w600, 1.4),
      titleSmall: s(14, FontWeight.w600, 1.4),
      bodyLarge: s(16, FontWeight.w400, 1.5),
      bodyMedium: s(14, FontWeight.w400, 1.5),
      bodySmall: s(12, FontWeight.w400, 1.45),
      labelLarge: s(15, FontWeight.w600, 1.2),
      labelMedium: s(13, FontWeight.w600, 1.2),
      labelSmall: s(11, FontWeight.w600, 1.2, spacing: 0.3),
    );
  }

  static ThemeData _build(Brightness brightness, JosentPalette p) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      primaryContainer: p.primaryContainer,
      onPrimaryContainer: p.onPrimaryContainer,
      primaryFixed: p.primaryFixed,
      primaryFixedDim: p.primaryFixedDim,
      secondary: p.gold,
      onSecondary: p.onGold,
      secondaryContainer: p.goldFixed,
      onSecondaryContainer: p.goldDeep,
      tertiary: p.success,
      onTertiary: brightness == Brightness.light ? Colors.white : p.successFixed,
      tertiaryContainer: p.successFixed,
      onTertiaryContainer: p.success,
      error: p.danger,
      onError: brightness == Brightness.light ? Colors.white : p.dangerFixed,
      errorContainer: p.dangerFixed,
      onErrorContainer: p.danger,
      surface: p.surface,
      onSurface: p.ink,
      onSurfaceVariant: p.inkMuted,
      surfaceContainerLowest: p.card,
      surfaceContainerLow: p.surfaceLow,
      surfaceContainer: p.surfaceContainer,
      surfaceContainerHigh: p.surfaceHigh,
      surfaceContainerHighest: p.surfaceHigh,
      outline: p.outline,
      outlineVariant: p.outline,
    );
    final text = _textTheme(p.ink);
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(JosentTokens.radiusPill));
    const buttonPadding = EdgeInsets.symmetric(horizontal: JosentTokens.spaceXl, vertical: JosentTokens.spaceMd);
    const minButton = Size(64, 48); // 48 dp touch target

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.surface,
      fontFamily: JosentTokens.fontBody,
      textTheme: text,
      extensions: [JosentColors(p)],
      visualDensity: VisualDensity.standard,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: p.surface,
        foregroundColor: p.ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: minButton,
          padding: buttonPadding,
          shape: shape,
          textStyle: text.labelLarge,
          animationDuration: JosentTokens.durationFast,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: minButton,
          padding: buttonPadding,
          shape: shape,
          textStyle: text.labelLarge,
          foregroundColor: p.primary,
          side: BorderSide(color: p.primary.withValues(alpha: 0.35)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(minimumSize: minButton, shape: shape, textStyle: text.labelLarge, foregroundColor: p.primary),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.card,
        contentPadding: const EdgeInsets.symmetric(horizontal: JosentTokens.spaceLg, vertical: 14),
        hintStyle: text.bodyLarge?.copyWith(color: p.inkMuted.withValues(alpha: 0.6)),
        labelStyle: text.bodyMedium?.copyWith(color: p.inkMuted),
        border: _border(p.outline),
        enabledBorder: _border(p.outline),
        focusedBorder: _border(p.primary, width: 2),
        errorBorder: _border(p.danger),
        focusedErrorBorder: _border(p.danger, width: 2),
        errorStyle: text.bodySmall?.copyWith(color: p.danger),
      ),
      cardTheme: CardThemeData(
        color: p.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(JosentTokens.radiusCard),
          side: BorderSide(color: p.outline.withValues(alpha: 0.5)),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: shape,
        labelStyle: text.labelMedium,
        side: BorderSide(color: p.outline),
        backgroundColor: p.card,
        selectedColor: p.primaryFixed,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.card,
        indicatorColor: p.primaryFixed,
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
        height: 68,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.ink,
        contentTextStyle: text.bodyMedium?.copyWith(color: p.surface),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(JosentTokens.radiusMd)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(JosentTokens.radiusCard)),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.outline.withValues(alpha: 0.6), space: 1, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.primary),
    );
  }

  static OutlineInputBorder _border(Color c, {double width = 1}) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(JosentTokens.radiusMd),
        borderSide: BorderSide(color: c, width: width),
      );
}
