import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/homigo_colors.dart';
import '../design/homigo_motion.dart';
import '../design/homigo_spacing.dart';

/// Primary pill CTA button (§7.4): press scale 0.97 + light haptic, inline
/// spinner preserving width during loading.
class HomigoPrimaryButton extends StatefulWidget {
  const HomigoPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final bool fullWidth;

  @override
  State<HomigoPrimaryButton> createState() => _HomigoPrimaryButtonState();
}

class _HomigoPrimaryButtonState extends State<HomigoPrimaryButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  @override
  Widget build(BuildContext context) {
    final Widget content = AnimatedScale(
      scale: _pressed && _enabled ? HomigoMotion.pressScale : 1.0,
      duration: HomigoMotion.fast,
      curve: HomigoMotion.enterCurve,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: HomigoSpacing.buttonHeight,
          minWidth: 120,
        ),
        child: Material(
          color: _enabled
              ? (_pressed ? HomigoColors.primaryPressed : HomigoColors.primary)
              : HomigoColors.line,
          shape: HomigoSpacing.pillShape(),
          child: InkWell(
            customBorder: HomigoSpacing.pillShape(),
            onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
            onTapCancel: () => setState(() => _pressed = false),
            onTapUp: (_) => setState(() => _pressed = false),
            onTap: _enabled
                ? () {
                    HapticFeedback.lightImpact();
                    widget.onPressed?.call();
                  }
                : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Opacity(
                    opacity: widget.loading ? 0.0 : 1.0,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        if (widget.icon != null) ...<Widget>[
                          Icon(
                            widget.icon,
                            size: 20,
                            color: _enabled ? Colors.white : HomigoColors.slate,
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                                  color: _enabled
                                      ? Colors.white
                                      : HomigoColors.slate,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.loading)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return widget.fullWidth
        ? SizedBox(width: double.infinity, child: content)
        : content;
  }
}

/// Secondary outlined button (1.5px primary border, §7.4).
class HomigoSecondaryButton extends StatelessWidget {
  const HomigoSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.fullWidth = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final Widget btn = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: HomigoSpacing.buttonHeight),
      child: OutlinedButton(
        onPressed: onPressed == null || loading
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed?.call();
              },
        style: OutlinedButton.styleFrom(
          backgroundColor: HomigoColors.surface,
          foregroundColor: HomigoColors.primary,
          side: const BorderSide(color: HomigoColors.primary, width: 1.5),
          shape: HomigoSpacing.pillShape(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
        child: loading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 19, color: HomigoColors.primary),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );

    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}

/// Outlined red destructive / decline button — never same visual weight as Accept (§7.4).
class HomigoDestructiveButton extends StatelessWidget {
  const HomigoDestructiveButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final Widget btn = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: HomigoSpacing.buttonHeight),
      child: OutlinedButton(
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                onPressed?.call();
              },
        style: OutlinedButton.styleFrom(
          backgroundColor: HomigoColors.surface,
          foregroundColor: HomigoColors.error,
          side: const BorderSide(color: HomigoColors.error, width: 1.5),
          shape: HomigoSpacing.pillShape(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 18, color: HomigoColors.error),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: btn) : btn;
  }
}
