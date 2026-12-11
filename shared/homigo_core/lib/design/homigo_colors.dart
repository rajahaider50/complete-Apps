import 'package:flutter/material.dart';

/// HOMIGO CARE brand colour tokens derived from the official logo (§7.1).
/// Light mode only. Must match admin/src/styles/tokens.css 1:1.
@immutable
abstract final class HomigoColors {
  // Brand & Accent
  static const Color primary = Color(0xFF0D5C6A);
  static const Color primaryPressed = Color(0xFF0A4955);
  static const Color aqua = Color(0xFF26B3BD);
  static const Color tealTint = Color(0xFFE8F6F7);
  static const Color accent = Color(0xFFF97E4E);
  static const Color accentTint = Color(0xFFFFF1EA);
  static const Color onAccent = Color(0xFF2B1100);
  static const Color star = Color(0xFFF5B73B);

  // Hero card gradient (§7.1)
  static const Color heroGradientEnd = Color(0xFF0F7E8C);
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[primary, heroGradientEnd],
  );

  // Neutrals
  static const Color bg = Color(0xFFF6FAFB);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF0F1F24);
  static const Color slate = Color(0xFF55666C);
  static const Color line = Color(0xFFE3ECEE);

  // Semantic Status
  static const Color success = Color(0xFF16A34A);
  static const Color successTint = Color(0xFFE7F6EC);
  static const Color warning = Color(0xFFD97706);
  static const Color warningTint = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFDC2626);
  static const Color errorTint = Color(0xFFFDECEC);

  // Glass chrome (§7.3)
  static const Color glassWhite = Color(0xC7FFFFFF); // 78% opacity
}
