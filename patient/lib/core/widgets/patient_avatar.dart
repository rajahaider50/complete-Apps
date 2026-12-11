import 'package:flutter/material.dart';
import 'package:homigo_core/homigo_core.dart';

/// Preset avatar style keys & custom vector portrait medallions (zero emoji).
abstract final class PatientAvatarPresets {
  static const List<String> ids = <String>[
    'avatar_01',
    'avatar_02',
    'avatar_03',
    'avatar_04',
    'avatar_05',
    'avatar_06',
  ];

  static Color bgColor(String id) => switch (id) {
        'avatar_02' => HomigoColors.aqua,
        'avatar_03' => HomigoColors.accent,
        'avatar_04' => HomigoColors.success,
        'avatar_05' => HomigoColors.star,
        'avatar_06' => HomigoColors.slate,
        _ => HomigoColors.primary,
      };
}

class PatientAvatarWidget extends StatelessWidget {
  const PatientAvatarWidget({
    super.key,
    this.avatarUrl,
    this.avatarStyle,
    this.size = 52,
  });

  final String? avatarUrl;
  final String? avatarStyle;
  final double size;

  @override
  Widget build(BuildContext context) {
    final String styleId = (avatarStyle != null &&
            PatientAvatarPresets.ids.contains(avatarStyle))
        ? avatarStyle!
        : 'avatar_01';

    if (avatarUrl != null && avatarUrl!.trim().isNotEmpty) {
      return ClipOval(
        child: Image.network(
          CloudinaryUrl.avatar256(avatarUrl!),
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _IllustrationCircle(
            styleId: styleId,
            size: size,
          ),
        ),
      );
    }

    return _IllustrationCircle(styleId: styleId, size: size);
  }
}

class _IllustrationCircle extends StatelessWidget {
  const _IllustrationCircle({
    required this.styleId,
    required this.size,
  });

  final String styleId;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: PatientAvatarPresets.bgColor(styleId).withValues(alpha: 0.14),
        shape: BoxShape.circle,
        border: Border.all(
          color: PatientAvatarPresets.bgColor(styleId).withValues(alpha: 0.35),
          width: 1.5,
        ),
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _AvatarSilhouettePainter(
          accent: PatientAvatarPresets.bgColor(styleId),
          variant: PatientAvatarPresets.ids.indexOf(styleId).clamp(0, 5),
        ),
      ),
    );
  }
}

class _AvatarSilhouettePainter extends CustomPainter {
  _AvatarSilhouettePainter({required this.accent, required this.variant});
  final Color accent;
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint bodyPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.fill;
    final Paint highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;

    final double cx = size.width / 2;
    // Head
    canvas.drawCircle(
      Offset(cx, size.height * 0.37),
      size.width * 0.17,
      bodyPaint,
    );
    // Shoulders arc
    final Rect shoulderRect = Rect.fromCenter(
      center: Offset(cx, size.height * 0.85),
      width: size.width * 0.68,
      height: size.height * 0.56,
    );
    canvas.drawOval(shoulderRect, bodyPaint);

    // Minimalist medical care badge detail per preset variant
    if (variant.isOdd) {
      canvas.drawCircle(
        Offset(cx + size.width * 0.18, size.height * 0.72),
        size.width * 0.06,
        highlightPaint,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, size.height * 0.68),
            width: size.width * 0.18,
            height: size.height * 0.05,
          ),
          const Radius.circular(4),
        ),
        highlightPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AvatarSilhouettePainter oldDelegate) =>
      oldDelegate.accent != accent || oldDelegate.variant != variant;
}
