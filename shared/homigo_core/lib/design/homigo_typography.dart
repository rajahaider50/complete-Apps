import 'package:flutter/material.dart';
import 'homigo_colors.dart';

/// HOMIGO CARE typography tokens (§7.2).
/// Uses locally bundled Inter (EN), Noto Nastaliq Urdu (UR display/body),
/// and Noto Naskh Arabic (UR compact labels/captions).
@immutable
abstract final class HomigoTypography {
  static const String fontInter = 'Inter';
  static const String fontUrduDisplay = 'NotoNastaliqUrdu';
  static const String fontUrduCompact = 'NotoNaskhArabic';

  static TextTheme textThemeForLocale(Locale locale) {
    final bool isUrdu = locale.languageCode == 'ur';
    if (isUrdu) {
      return const TextTheme(
        displaySmall: TextStyle(
          fontFamily: fontUrduDisplay,
          fontSize: 28,
          height: 2.1,
          fontWeight: FontWeight.w700,
          color: HomigoColors.ink,
        ),
        titleLarge: TextStyle(
          fontFamily: fontUrduDisplay,
          fontSize: 20,
          height: 2.0,
          fontWeight: FontWeight.w600,
          color: HomigoColors.ink,
        ),
        titleMedium: TextStyle(
          fontFamily: fontUrduDisplay,
          fontSize: 17,
          height: 2.0,
          fontWeight: FontWeight.w600,
          color: HomigoColors.ink,
        ),
        bodyLarge: TextStyle(
          fontFamily: fontUrduDisplay,
          fontSize: 15,
          height: 2.0,
          fontWeight: FontWeight.w400,
          color: HomigoColors.ink,
        ),
        bodyMedium: TextStyle(
          fontFamily: fontUrduDisplay,
          fontSize: 15,
          height: 2.0,
          fontWeight: FontWeight.w400,
          color: HomigoColors.slate,
        ),
        labelLarge: TextStyle(
          fontFamily: fontUrduCompact,
          fontSize: 14,
          height: 1.5,
          fontWeight: FontWeight.w600,
          color: HomigoColors.ink,
        ),
        bodySmall: TextStyle(
          fontFamily: fontUrduCompact,
          fontSize: 12,
          height: 1.5,
          fontWeight: FontWeight.w500,
          color: HomigoColors.slate,
        ),
      );
    }

    return const TextTheme(
      displaySmall: TextStyle(
        fontFamily: fontInter,
        fontSize: 32,
        height: 38 / 32,
        letterSpacing: -0.64,
        fontWeight: FontWeight.w700,
        color: HomigoColors.ink,
      ),
      titleLarge: TextStyle(
        fontFamily: fontInter,
        fontSize: 22,
        height: 28 / 22,
        fontWeight: FontWeight.w600,
        color: HomigoColors.ink,
      ),
      titleMedium: TextStyle(
        fontFamily: fontInter,
        fontSize: 17,
        height: 24 / 17,
        fontWeight: FontWeight.w600,
        color: HomigoColors.ink,
      ),
      bodyLarge: TextStyle(
        fontFamily: fontInter,
        fontSize: 15,
        height: 22 / 15,
        fontWeight: FontWeight.w400,
        color: HomigoColors.ink,
      ),
      bodyMedium: TextStyle(
        fontFamily: fontInter,
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w400,
        color: HomigoColors.slate,
      ),
      labelLarge: TextStyle(
        fontFamily: fontInter,
        fontSize: 14,
        height: 20 / 14,
        fontWeight: FontWeight.w600,
        color: HomigoColors.ink,
      ),
      bodySmall: TextStyle(
        fontFamily: fontInter,
        fontSize: 12,
        height: 16 / 12,
        fontWeight: FontWeight.w500,
        color: HomigoColors.slate,
      ),
    );
  }

  /// Tabular numeric style for prices, counts, booking IDs, and slot times.
  static const TextStyle tabular = TextStyle(
    fontFamily: fontInter,
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );
}
