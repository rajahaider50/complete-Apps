import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Professional In-App Notifications Screen (D-NOTIF / [ADD-13]).
/// Grouped by Today / Yesterday / Earlier, marks read on tap, navigates by refType.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  String _groupBucket(int? createdAtMs, DateTime karachiToday) {
    if (createdAtMs == null) return 'today';
    final DateTime dt = DateTime.fromMillisecondsSinceEpoch(
      createdAtMs,
      isUtc: true,
    ).add(SlotUtils.karachiOffset);
    final DateTime dDate = DateTime.utc(dt.year, dt.month, dt.day);
    final DateTime today = DateTime.utc(
      karachiToday.year,
      karachiToday.month,
      karachiToday.day,
    );
    final int diff = today.difference(dDate).inDays;
    if (diff <= 0) return 'today';
    if (diff == 1) return 'yesterday';
    return 'earlier';
  }

  IconData _iconFor(NotificationType type) {
    return switch (type) {
      NotificationType.proApproved => LucideIcons.badgeCheck,
      NotificationType.proRejected => LucideIcons.circleX,
      NotificationType.proSuspended => LucideIcons.ban,
      NotificationType.bookingCancelled ||
      NotificationType.bookingDeclined =>
        LucideIcons.calendarX,
      NotificationType.reminder => LucideIcons.bellRing,
      _ => LucideIcons.calendarCheck,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AsyncValue<List<AppNotification>> notifAsync =
        ref.watch(proNotificationsProvider);
    final List<AppNotification> items =
        notifAsync.valueOrNull ?? const <AppNotification>[];
    final bool hasUnread = items.any((AppNotification n) => !n.read);

    return Scaffold(
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'notifications'),
        showBack: true,
        actions: <Widget>[
          if (hasUnread)
            TextButton(
              onPressed: isOffline
                  ? null
                  : () => ref
                      .read(professionalRepositoryProvider)
                      .markAllNotificationsRead(items),
              child: Text(HomigoStrings.tr(lang, 'mark_all_read')),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (isOffline) HomigoOfflineBanner(lang: lang),
          Expanded(
            child: notifAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(HomigoSpacing.screenGutter),
                child: HomigoListSkeleton(count: 4),
              ),
              error: (Object err, _) => HomigoErrorState(
                message: ErrorMapper.localize(err, lang),
                retryLabel: HomigoStrings.tr(lang, 'retry'),
                onRetry: () => ref.invalidate(proNotificationsProvider),
              ),
              data: (List<AppNotification> list) {
                if (list.isEmpty) {
                  return HomigoEmptyState(
                    icon: LucideIcons.bellOff,
                    message: HomigoStrings.tr(lang, 'no_notifications'),
                  );
                }

                final DateTime now = SlotUtils.karachiNow();
                final List<AppNotification> today = <AppNotification>[];
                final List<AppNotification> yesterday = <AppNotification>[];
                final List<AppNotification> earlier = <AppNotification>[];

                for (final AppNotification n in list) {
                  switch (_groupBucket(n.createdAtMs, now)) {
                    case 'today':
                      today.add(n);
                    case 'yesterday':
                      yesterday.add(n);
                    default:
                      earlier.add(n);
                  }
                }

                return ListView(
                  padding: const EdgeInsets.all(HomigoSpacing.screenGutter),
                  children: <Widget>[
                    if (today.isNotEmpty) ...<Widget>[
                      _SectionHeader(label: HomigoStrings.tr(lang, 'today')),
                      ...today.map((AppNotification n) => _NotifCard(
                            notif: n,
                            lang: lang,
                            icon: _iconFor(n.type),
                            onTap: () => _handleTap(context, ref, n),
                          )),
                    ],
                    if (yesterday.isNotEmpty) ...<Widget>[
                      _SectionHeader(
                          label: HomigoStrings.tr(lang, 'yesterday')),
                      ...yesterday.map((AppNotification n) => _NotifCard(
                            notif: n,
                            lang: lang,
                            icon: _iconFor(n.type),
                            onTap: () => _handleTap(context, ref, n),
                          )),
                    ],
                    if (earlier.isNotEmpty) ...<Widget>[
                      _SectionHeader(label: HomigoStrings.tr(lang, 'earlier')),
                      ...earlier.map((AppNotification n) => _NotifCard(
                            notif: n,
                            lang: lang,
                            icon: _iconFor(n.type),
                            onTap: () => _handleTap(context, ref, n),
                          )),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleTap(
    BuildContext context,
    WidgetRef ref,
    AppNotification notif,
  ) async {
    if (!notif.read) {
      await ref
          .read(professionalRepositoryProvider)
          .markNotificationRead(notif.id);
    }
    if (!context.mounted) return;
    if (notif.refType == 'professional' ||
        notif.type == NotificationType.proApproved ||
        notif.type == NotificationType.proRejected ||
        notif.type == NotificationType.proSuspended) {
      context.go('/status');
    } else {
      context.go('/appointments');
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: HomigoColors.slate,
            ),
      ),
    );
  }
}

class _NotifCard extends StatelessWidget {
  const _NotifCard({
    required this.notif,
    required this.lang,
    required this.icon,
    required this.onTap,
  });

  final AppNotification notif;
  final LanguageCode lang;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: HomigoCard(
        color: notif.read ? HomigoColors.surface : HomigoColors.tealTint,
        borderColor: notif.read
            ? HomigoColors.line
            : HomigoColors.primary.withValues(alpha: 0.3),
        onTap: onTap,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                color: HomigoColors.surface,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: HomigoColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          notif.title.resolve(lang),
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                      ),
                      if (!notif.read)
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: HomigoColors.accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    notif.body.resolve(lang),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
