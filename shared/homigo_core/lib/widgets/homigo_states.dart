import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../design/homigo_colors.dart';
import '../design/homigo_motion.dart';
import '../design/homigo_spacing.dart';
import '../l10n/homigo_strings.dart';
import '../models/enums.dart';
import 'homigo_button.dart';
import 'homigo_card.dart';

/// Soft skeleton shimmer placeholder (§7.4).
class HomigoSkeletonBox extends StatefulWidget {
  const HomigoSkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = 12,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<HomigoSkeletonBox> createState() => _HomigoSkeletonBoxState();
}

class _HomigoSkeletonBoxState extends State<HomigoSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        final double t = reduceMotion ? 0.5 : _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            color: Color.lerp(
              HomigoColors.line.withValues(alpha: 0.55),
              HomigoColors.tealTint,
              t,
            ),
          ),
        );
      },
    );
  }
}

class HomigoListSkeleton extends StatelessWidget {
  const HomigoListSkeleton({super.key, this.count = 3});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List<Widget>.generate(count, (int i) {
        return Padding(
          padding: const EdgeInsets.only(bottom: HomigoSpacing.cardGap),
          child: HomigoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const <Widget>[
                HomigoSkeletonBox(width: 160, height: 18),
                SizedBox(height: 10),
                HomigoSkeletonBox(height: 14),
                SizedBox(height: 8),
                HomigoSkeletonBox(width: 110, height: 14),
              ],
            ),
          ),
        );
      }),
    );
  }
}

/// Empty state widget with icon, concise message, and optional action button (§7.4).
class HomigoEmptyState extends StatelessWidget {
  const HomigoEmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: HomigoColors.tealTint,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 28, color: HomigoColors.primary),
            ),
            const SizedBox(height: 14),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: HomigoColors.slate,
                  ),
            ),
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 16),
              HomigoSecondaryButton(
                label: actionLabel!,
                onPressed: onAction,
                fullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state with icon, reason, and Retry button (§7.4).
class HomigoErrorState extends StatelessWidget {
  const HomigoErrorState({
    super.key,
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: HomigoCard(
          borderColor: HomigoColors.error.withValues(alpha: 0.35),
          color: HomigoColors.errorTint,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                LucideIcons.circleAlert,
                size: 32,
                color: HomigoColors.error,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: HomigoColors.ink,
                    ),
              ),
              const SizedBox(height: 14),
              HomigoSecondaryButton(
                label: retryLabel,
                icon: LucideIcons.refreshCw,
                onPressed: onRetry,
                fullWidth: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Slim offline banner ("You're offline — showing saved data", §7.4 / ADD-10).
class HomigoOfflineBanner extends StatelessWidget {
  const HomigoOfflineBanner({super.key, required this.lang});
  final LanguageCode lang;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: HomigoColors.warningTint,
      child: Row(
        children: <Widget>[
          const Icon(LucideIcons.wifiOff, size: 16, color: HomigoColors.warning),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              HomigoStrings.tr(lang, 'offline_banner'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HomigoColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Prototype medical disclaimer box shown on Splash, Login, Profile footer (§7.9).
class HomigoDisclaimerBanner extends StatelessWidget {
  const HomigoDisclaimerBanner({
    super.key,
    required this.text,
  });

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HomigoColors.tealTint.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: HomigoColors.line),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Icon(
              LucideIcons.info,
              size: 16,
              color: HomigoColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: HomigoColors.slate,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Visible DEMO pill (§13.2 & R10).
class HomigoDemoRibbon extends StatelessWidget {
  const HomigoDemoRibbon({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: HomigoColors.accentTint,
        borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
        border: Border.all(color: HomigoColors.accent.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: HomigoColors.onAccent,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

/// 500ms ring pulse + animated check-mark path without confetti (§7.6).
class HomigoSuccessCheckmark extends StatefulWidget {
  const HomigoSuccessCheckmark({super.key, this.size = 72});
  final double size;

  @override
  State<HomigoSuccessCheckmark> createState() => _HomigoSuccessCheckmarkState();
}

class _HomigoSuccessCheckmarkState extends State<HomigoSuccessCheckmark>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: HomigoMotion.successCheck,
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return CustomPaint(
          size: Size.square(widget.size),
          painter: _CheckPainter(progress: _controller.value),
        );
      },
    );
  }
}

class _CheckPainter extends CustomPainter {
  _CheckPainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = size.width * 0.42;

    final Paint bgPaint = Paint()
      ..color = HomigoColors.successTint
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    final Paint ringPaint = Paint()
      ..color = HomigoColors.success
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, radius * (0.88 + 0.12 * progress), ringPaint);

    final Path path = Path()
      ..moveTo(size.width * 0.30, size.height * 0.52)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.72, size.height * 0.36);

    final double checkProgress = ((progress - 0.2) / 0.8).clamp(0.0, 1.0);
    final Paint checkPaint = Paint()
      ..color = HomigoColors.success
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    for (final metric in path.computeMetrics()) {
      final Path partial =
          metric.extractPath(0, metric.length * checkProgress);
      canvas.drawPath(partial, checkPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
