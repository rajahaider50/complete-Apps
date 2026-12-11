import 'package:flutter/animation.dart';
import 'package:flutter/physics.dart';

/// HOMIGO CARE motion durations, curves, and spring physics (§7.6).
abstract final class HomigoMotion {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 380);
  static const Duration splashLogo = Duration(milliseconds: 400);
  static const Duration taglineStagger = Duration(milliseconds: 60);
  static const Duration countUp = Duration(milliseconds: 600);
  static const Duration langFade = Duration(milliseconds: 200);
  static const Duration listStagger = Duration(milliseconds: 40);
  static const Duration successCheck = Duration(milliseconds: 500);

  static const int maxStaggeredItems = 8;
  static const double pressScale = 0.97;

  static const Curve enterCurve = Curves.easeOutCubic;
  static const Curve exitCurve = Curves.easeInCubic;

  static const SpringDescription sheetSpring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 30,
  );
}
