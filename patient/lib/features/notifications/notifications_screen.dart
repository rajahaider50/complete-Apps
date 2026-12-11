import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Patient Notifications screen grouped by Today / Yesterday / Earlier (P9).
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  String _bucketFor(int? ms, LanguageCode lang) {
    if (ms == null) return HomigoStrings.tr(lang, 'today');
    final DateTime dt =
        DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).add(
      SlotUtils.karachiOffset,
    );
    final DateTime now = SlotUtils.karachiNow();
    final String ymd = SlotUtils.formatYmd(dt);
    final String today = SlotUtils.formatYmd(now);
    final String yesterday =
        SlotUtils.formatYmd(now.subtract(const Duration(days: 1)));
    if (ymd == today) return HomigoStrings.tr(lang, 'today');
    if (ymd == yesterday) return HomigoStrings.tr(lang, 'yesterday');
    return HomigoStrings.tr(lang, 'earlier');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final user = ref.watch(authUserProvider).valueOrNull;
    final AsyncValue<List<AppNotification>> notifsAsync =
        ref.watch(patientNotificationsProvider);

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'notifications'),
        showBack: true,
        actions: <Widget>[
          if (user != null)
            TextButton(
              onPressed: () => ref
                  .read(patientRepositoryProvider)
                  .markAllNotificationsRead(user.uid),
              child: Text(HomigoStrings.tr(lang, 'mark_all_read')),
            ),
        ],
      ),
      body: notifsAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: HomigoListSkeleton(count: 4),
        ),
        error: (Object err, _) => HomigoErrorState(
          message: ErrorMapper.localize(err, lang),
          retryLabel: HomigoStrings.tr(lang, 'retry'),
          onRetry: () => ref.invalidate(patientNotificationsProvider),
        ),
        data: (List<AppNotification> items) {
          if (items.isEmpty) {
            return HomigoEmptyState(
              icon: LucideIcons.bellOff,
              message: HomigoStrings.tr(lang, 'no_notifications'),
            );
          }

          final Map<String, List<AppNotification>> grouped =
              <String, List<AppNotification>>{};
          for (final AppNotification n in items) {
            final String bucket = _bucketFor(n.createdAtMs, lang);
            grouped.putIfAbsent(bucket, () => <AppNotification>[]).add(n);
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
            children: grouped.entries.map((MapEntry<String, List<AppNotification>> e) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 6),
                    child: Text(
                      e.key,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: HomigoColors.slate,
                          ),
                    ),
                  ),
                  ...e.value.map((AppNotification n) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: HomigoCard(
                        color: n.read
                            ? HomigoColors.surface
                            : HomigoColors.tealTint.withValues(alpha: 0.65),
                        onTap: () async {
                          if (!n.read) {
                            await ref
                                .read(patientRepositoryProvider)
                                .markNotificationRead(n.id);
                          }
                          if (context.mounted &&
                              n.refType == 'appointment' &&
                              n.refId.isNotEmpty) {
                            context.push('/appointment/${n.refId}');
                          }
                        },
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: 10,
                              height: 10,
                              margin: const EdgeInsets.only(top: 6),
                              decoration: BoxDecoration(
                                color: n.read
                                    ? Colors.transparent
                                    : HomigoColors.accent,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    n.title.resolve(lang),
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    n.body.resolve(lang),
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(color: HomigoColors.slate),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
