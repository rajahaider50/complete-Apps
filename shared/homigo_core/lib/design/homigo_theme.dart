import 'package:flutter/material.dart';
import 'homigo_colors.dart';
import 'homigo_spacing.dart';
import 'homigo_typography.dart';

/// Builds the light-only HOMIGO CARE Material 3 theme tuned for iPhone-grade feel on Android.
abstract final class HomigoTheme {
  static ThemeData light({Locale locale = const Locale('en')}) {
    final TextTheme textTheme = HomigoTypography.textThemeForLocale(locale);

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: HomigoColors.bg,
      colorScheme: const ColorScheme.light(
        primary: HomigoColors.primary,
        onPrimary: Colors.white,
        secondary: HomigoColors.aqua,
        onSecondary: Colors.white,
        tertiary: HomigoColors.accent,
        onTertiary: HomigoColors.onAccent,
        surface: HomigoColors.surface,
        onSurface: HomigoColors.ink,
        onSurfaceVariant: HomigoColors.slate,
        outline: HomigoColors.line,
        error: HomigoColors.error,
        onError: Colors.white,
      ),
      textTheme: textTheme,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: HomigoColors.glassWhite,
        foregroundColor: HomigoColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: HomigoSpacing.appBarHeight,
        titleTextStyle: textTheme.titleMedium,
      ),
      cardTheme: CardThemeData(
        color: HomigoColors.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: HomigoSpacing.cardShape(),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: HomigoColors.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HomigoSpacing.radiusInput),
          borderSide: const BorderSide(color: HomigoColors.line, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HomigoSpacing.radiusInput),
          borderSide: const BorderSide(color: HomigoColors.line, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HomigoSpacing.radiusInput),
          borderSide: const BorderSide(color: HomigoColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(HomigoSpacing.radiusInput),
          borderSide: const BorderSide(color: HomigoColors.error, width: 1.5),
        ),
      ),
      dividerColor: HomigoColors.line,
    );
  }
}
