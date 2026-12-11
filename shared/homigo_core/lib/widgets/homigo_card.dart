import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../design/homigo_colors.dart';
import '../design/homigo_motion.dart';
import '../design/homigo_spacing.dart';
import '../l10n/homigo_strings.dart';
import '../models/enums.dart';

/// Standard card with continuous squircle corners & soft brand-tinted shadow (§7.3).
class HomigoCard extends StatelessWidget {
  const HomigoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(HomigoSpacing.cardPadding),
    this.onTap,
    this.color = HomigoColors.surface,
    this.borderColor = HomigoColors.line,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final ShapeBorder shape = ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(HomigoSpacing.radiusCard),
      side: BorderSide(color: borderColor, width: 1),
    );
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(HomigoSpacing.radiusCard),
        boxShadow: HomigoSpacing.shadowSm,
      ),
      child: Material(
        color: color,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              )
            : Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Hero card with 135° primary teal gradient & subtle roof watermark (§7.1).
class HomigoHeroCard extends StatelessWidget {
  const HomigoHeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: HomigoColors.heroGradient,
        borderRadius: BorderRadius.circular(HomigoSpacing.radiusCard),
        boxShadow: HomigoSpacing.shadowMd,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          PositionedDirectional(
            end: -14,
            bottom: -18,
            child: Opacity(
              opacity: 0.06,
              child: Icon(
                LucideIcons.house,
                size: 132,
                color: Colors.white,
              ),
            ),
          ),
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Status pill with icon + text + soft semantic colour (never colour alone, §7.1).
class HomigoStatusPill extends StatelessWidget {
  const HomigoStatusPill({
    super.key,
    required this.status,
    required this.lang,
  });

  final String status;
  final LanguageCode lang;

  @override
  Widget build(BuildContext context) {
    final String upper = status.toUpperCase();
    final (Color bg, Color fg, IconData icon, String key) = switch (upper) {
      'APPROVED' || 'CONFIRMED' => (
          HomigoColors.successTint,
          HomigoColors.success,
          LucideIcons.circleCheck,
          upper == 'APPROVED' ? 'status_approved' : 'status_confirmed',
        ),
      'COMPLETED' => (
          HomigoColors.tealTint,
          HomigoColors.primary,
          LucideIcons.badgeCheck,
          'status_completed',
        ),
      'REJECTED' || 'DECLINED' || 'CANCELLED' => (
          HomigoColors.errorTint,
          HomigoColors.error,
          LucideIcons.circleX,
          upper == 'REJECTED'
              ? 'status_rejected'
              : upper == 'DECLINED'
                  ? 'status_declined'
                  : 'status_cancelled',
        ),
      'SUSPENDED' || 'DELETED' => (
          HomigoColors.line,
          HomigoColors.slate,
          LucideIcons.ban,
          'status_suspended',
        ),
      'DRAFT' => (
          HomigoColors.line,
          HomigoColors.slate,
          LucideIcons.filePenLine,
          'status_draft',
        ),
      _ => (
          HomigoColors.warningTint,
          HomigoColors.warning,
          LucideIcons.clock,
          'status_pending',
        ),
    };

    return AnimatedContainer(
      duration: HomigoMotion.base,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 5),
          Text(
            HomigoStrings.tr(lang, key),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

/// Filter / selectable chip (§7.4).
class HomigoFilterChip extends StatelessWidget {
  const HomigoFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? HomigoColors.tealTint : HomigoColors.surface,
      borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
      child: InkWell(
        borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
            border: Border.all(
              color: selected ? HomigoColors.primary : HomigoColors.line,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? HomigoColors.primary : HomigoColors.slate,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color:
                          selected ? HomigoColors.primary : HomigoColors.ink,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
