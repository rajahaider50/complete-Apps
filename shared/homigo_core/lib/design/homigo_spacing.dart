import 'package:flutter/material.dart';

/// HOMIGO CARE spacing, radii, touch targets, and brand-tinted shadows (§7.3).
@immutable
abstract final class HomigoSpacing {
  // Grid & Layout
  static const double grid = 8;
  static const double screenGutter = 20;
  static const double cardPadding = 16;
  static const double cardGap = 12;
  static const double sectionGap = 24;
  static const double appBarHeight = 56;
  static const double bottomNavHeight = 72;
  static const double buttonHeight = 52;
  static const double chipHeight = 36;
  static const double minTouchTarget = 48;

  // Radii
  static const double radiusCard = 16;
  static const double radiusInput = 16;
  static const double radiusButtonPill = 26;
  static const double radiusChip = 999;
  static const double radiusSheetTop = 28;
  static const double radiusDialog = 24;

  static ContinuousRectangleBorder cardShape() => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(radiusCard),
        side: const BorderSide(color: Color(0xFFE3ECEE), width: 1),
      );

  static ContinuousRectangleBorder pillShape() => ContinuousRectangleBorder(
        borderRadius: BorderRadius.circular(radiusButtonPill),
      );

  // Brand-tinted shadows (no hard black shadows)
  static const List<BoxShadow> shadowSm = <BoxShadow>[
    BoxShadow(
      color: Color(0x0F0D5C6A), // rgba(13, 92, 106, 0.06)
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
  ];

  static const List<BoxShadow> shadowMd = <BoxShadow>[
    BoxShadow(
      color: Color(0x140D5C6A), // rgba(13, 92, 106, 0.08)
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];
}
