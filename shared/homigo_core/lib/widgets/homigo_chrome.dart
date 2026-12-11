import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../design/homigo_colors.dart';
import '../design/homigo_spacing.dart';
import '../models/enums.dart';

/// Instant "EN | UR" segmented pill (§7.4 & §7.8).
class HomigoLanguageToggle extends StatelessWidget {
  const HomigoLanguageToggle({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final LanguageCode current;
  final ValueChanged<LanguageCode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: HomigoColors.tealTint,
        borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
        border: Border.all(color: HomigoColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _PillSegment(
            label: 'EN',
            selected: current == LanguageCode.en,
            onTap: () => onChanged(LanguageCode.en),
          ),
          _PillSegment(
            label: 'UR',
            selected: current == LanguageCode.ur,
            onTap: () => onChanged(LanguageCode.ur),
          ),
        ],
      ),
    );
  }
}

class _PillSegment extends StatelessWidget {
  const _PillSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        constraints: const BoxConstraints(minWidth: 38, minHeight: 30),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? HomigoColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(HomigoSpacing.radiusChip),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: selected ? Colors.white : HomigoColors.primary,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}

class HomigoNavDestination {
  const HomigoNavDestination({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final int badgeCount;
}

/// 72dp translucent glass bottom nav bar with 20px backdrop blur & hairline border (§7.3 & §7.7).
class HomigoGlassBottomNav extends StatelessWidget {
  const HomigoGlassBottomNav({
    super.key,
    required this.destinations,
    required this.currentIndex,
    required this.onTap,
  });

  final List<HomigoNavDestination> destinations;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.of(context).padding.bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          height: HomigoSpacing.bottomNavHeight + bottomInset,
          padding: EdgeInsets.only(bottom: bottomInset),
          decoration: const BoxDecoration(
            color: HomigoColors.glassWhite,
            border: Border(
              top: BorderSide(color: HomigoColors.line, width: 1),
            ),
          ),
          child: Row(
            children: List<Widget>.generate(destinations.length, (int i) {
              final HomigoNavDestination item = destinations[i];
              final bool active = i == currentIndex;
              final Color color =
                  active ? HomigoColors.primary : HomigoColors.slate;
              return Expanded(
                child: Semantics(
                  button: true,
                  selected: active,
                  label: item.label,
                  child: InkWell(
                    onTap: () => onTap(i),
                    child: SizedBox(
                      height: HomigoSpacing.bottomNavHeight,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Stack(
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              Icon(item.icon, size: 22, color: color),
                              if (item.badgeCount > 0)
                                PositionedDirectional(
                                  end: -6,
                                  top: -4,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: const BoxDecoration(
                                      color: HomigoColors.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: color,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                          ),
                          const SizedBox(height: 3),
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: active ? 5 : 0,
                            height: active ? 5 : 0,
                            decoration: const BoxDecoration(
                              color: HomigoColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

/// Top glass AppBar with RTL-mirrored back arrow and optional trailing widgets (§7.7).
class HomigoAppBar extends StatelessWidget implements PreferredSizeWidget {
  const HomigoAppBar({
    super.key,
    required this.title,
    this.showBack = false,
    this.actions,
    this.leading,
  });

  final String title;
  final bool showBack;
  final List<Widget>? actions;
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(HomigoSpacing.appBarHeight);

  @override
  Widget build(BuildContext context) {
    final bool isRtl = Directionality.of(context) == TextDirection.rtl;
    return AppBar(
      automaticallyImplyLeading: false,
      leading: leading ??
          (showBack
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: Icon(
                    isRtl ? LucideIcons.arrowRight : LucideIcons.arrowLeft,
                    size: 22,
                    color: HomigoColors.ink,
                  ),
                )
              : null),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: actions,
    );
  }
}

/// Helper to open a styled bottom sheet with drag handle & 28dp top radius (§7.4).
Future<T?> showHomigoModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HomigoColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(HomigoSpacing.radiusSheetTop),
      ),
    ),
    builder: (BuildContext ctx) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: HomigoColors.line,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 12),
              Flexible(child: builder(ctx)),
            ],
          ),
        ),
      );
    },
  );
}
