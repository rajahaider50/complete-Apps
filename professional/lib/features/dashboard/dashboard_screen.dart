import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Professional Dashboard (D6):
/// Greeting, status chip, unread bell, Accepting bookings [ADD-15] & Online now [ADD-09],
/// 6 count-up stat cards, Next 3 appointments with Accept/Decline, and Quick Actions.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final Professional? pro =
        ref.watch(currentProfessionalProvider).valueOrNull;
    final List<Appointment> appointments =
        ref.watch(proAppointmentsProvider).valueOrNull ?? const <Appointment>[];
    final int unreadCount = (ref.watch(proNotificationsProvider).valueOrNull ??
            const <AppNotification>[])
        .where((AppNotification n) => !n.read)
        .length;
    final bool isOnline = ref.watch(onlinePresenceProvider);

    if (pro == null) {
      return const Scaffold(
        body: Padding(
          padding: EdgeInsets.all(20),
          child: HomigoListSkeleton(count: 3),
        ),
      );
    }

    final String todayYmd = SlotUtils.formatYmd(SlotUtils.karachiNow());
    final int todayCount = appointments
        .where((Appointment a) =>
            a.date == todayYmd &&
            (a.status == AppointmentStatus.pending ||
                a.status == AppointmentStatus.confirmed))
        .length;
    final int upcomingCount = appointments
        .where((Appointment a) => a.status == AppointmentStatus.confirmed)
        .length;
    final int pendingCount = appointments
        .where((Appointment a) => a.status == AppointmentStatus.pending)
        .length;
    final int completedCount = appointments
        .where((Appointment a) => a.status == AppointmentStatus.completed)
        .length;
    final int totalPatients = appointments
        .map((Appointment a) => a.patientId)
        .toSet()
        .length;

    final List<Appointment> nextThree = appointments
        .where((Appointment a) =>
            a.status == AppointmentStatus.pending ||
            a.status == AppointmentStatus.confirmed)
        .take(3)
        .toList();

    return Scaffold(
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'nav_dashboard'),
        leading: Padding(
          padding: const EdgeInsets.all(10),
          child: Image.asset('assets/images/homigo_logo.png'),
        ),
        actions: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              IconButton(
                tooltip: HomigoStrings.tr(lang, 'notifications'),
                onPressed: () => context.push('/notifications'),
                icon: const Icon(LucideIcons.bell, size: 22),
              ),
              if (unreadCount > 0)
                PositionedDirectional(
                  end: 10,
                  top: 10,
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
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: HomigoLanguageToggle(
                current: lang,
                onChanged: (LanguageCode next) =>
                    ref.read(languageProvider.notifier).setLanguage(next),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (isOffline) HomigoOfflineBanner(lang: lang),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(proAppointmentsProvider);
                ref.invalidate(currentProfessionalProvider);
              },
              child: ListView(
                physics: const BouncingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                padding: const EdgeInsets.fromLTRB(
                  HomigoSpacing.screenGutter,
                  HomigoSpacing.screenGutter,
                  HomigoSpacing.screenGutter,
                  108,
                ),
                children: <Widget>[
                  HomigoHeroCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            HomigoStatusPill(
                              status: pro.status.value,
                              lang: lang,
                            ),
                            if (pro.isDemo)
                              HomigoDemoRibbon(
                                label: HomigoStrings.tr(lang, 'demo_badge'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '${HomigoStrings.tr(lang, 'greeting')}, ${pro.fullName}',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${pro.specialty} · ${pro.city}',
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Toggles card: Accepting bookings [ADD-15] + Online now [ADD-09]
                  HomigoCard(
                    child: Column(
                      children: <Widget>[
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: pro.acceptingBookings,
                          activeColor: HomigoColors.primary,
                          secondary: const Icon(
                            LucideIcons.calendarCheck,
                            color: HomigoColors.primary,
                          ),
                          title: Text(
                            HomigoStrings.tr(lang, 'accepting_bookings'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          onChanged: isOffline
                              ? null
                              : (bool val) => ref
                                  .read(professionalRepositoryProvider)
                                  .setAcceptingBookings(pro.id, val),
                        ),
                        const Divider(height: 1),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          value: isOnline,
                          activeColor: HomigoColors.success,
                          secondary: Icon(
                            LucideIcons.radio,
                            color: isOnline
                                ? HomigoColors.success
                                : HomigoColors.slate,
                          ),
                          title: Text(
                            HomigoStrings.tr(lang, 'online_now'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          onChanged: isOffline
                              ? null
                              : (bool val) async {
                                  ref
                                      .read(onlinePresenceProvider.notifier)
                                      .state = val;
                                  await ref
                                      .read(professionalRepositoryProvider)
                                      .setOnlinePresence(pro.id, val);
                                },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // 6 Stat Cards (count-up 600ms)
                  GridView.count(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.55,
                    children: <Widget>[
                      _CountUpStatCard(
                        icon: LucideIcons.calendar,
                        label: HomigoStrings.tr(lang, 'stat_today'),
                        targetValue: todayCount.toDouble(),
                      ),
                      _CountUpStatCard(
                        icon: LucideIcons.clock,
                        label: HomigoStrings.tr(lang, 'stat_upcoming'),
                        targetValue: upcomingCount.toDouble(),
                      ),
                      _CountUpStatCard(
                        icon: LucideIcons.inbox,
                        label: HomigoStrings.tr(lang, 'stat_pending'),
                        targetValue: pendingCount.toDouble(),
                        highlight: pendingCount > 0,
                      ),
                      _CountUpStatCard(
                        icon: LucideIcons.circleCheck,
                        label: HomigoStrings.tr(lang, 'stat_completed'),
                        targetValue: completedCount.toDouble(),
                      ),
                      _CountUpStatCard(
                        icon: LucideIcons.star,
                        label: HomigoStrings.tr(lang, 'stat_rating'),
                        targetValue: pro.avgRating,
                        decimals: 1,
                        iconColor: HomigoColors.star,
                      ),
                      _CountUpStatCard(
                        icon: LucideIcons.users,
                        label: HomigoStrings.tr(lang, 'stat_patients'),
                        targetValue: totalPatients.toDouble(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  // Quick Actions
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: HomigoSecondaryButton(
                          label: HomigoStrings.tr(lang, 'set_availability'),
                          icon: LucideIcons.calendarClock,
                          onPressed: () => context.go('/availability'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: HomigoSecondaryButton(
                          label: HomigoStrings.tr(lang, 'view_profile'),
                          icon: LucideIcons.userRound,
                          onPressed: () => context.go('/profile'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text(
                    HomigoStrings.tr(lang, 'next_appointments'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  if (nextThree.isEmpty)
                    HomigoCard(
                      child: HomigoEmptyState(
                        icon: LucideIcons.calendarX,
                        message: HomigoStrings.tr(lang, 'no_appointments'),
                      ),
                    )
                  else
                    ...nextThree.map((Appointment appt) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _DashboardNextCard(
                          appt: appt,
                          lang: lang,
                          isOffline: isOffline,
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CountUpStatCard extends StatelessWidget {
  const _CountUpStatCard({
    required this.icon,
    required this.label,
    required this.targetValue,
    this.decimals = 0,
    this.highlight = false,
    this.iconColor = HomigoColors.primary,
  });

  final IconData icon;
  final String label;
  final double targetValue;
  final int decimals;
  final bool highlight;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return HomigoCard(
      color: highlight ? HomigoColors.warningTint : HomigoColors.surface,
      borderColor: highlight
          ? HomigoColors.warning.withValues(alpha: 0.45)
          : HomigoColors.line,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Icon(icon, size: 20, color: highlight ? HomigoColors.warning : iconColor),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: targetValue),
            duration: HomigoMotion.countUp,
            curve: HomigoMotion.enterCurve,
            builder: (BuildContext context, double val, _) {
              final String formatted = decimals > 0
                  ? val.toStringAsFixed(decimals)
                  : val.round().toString();
              return Text(
                formatted,
                style: HomigoTypography.tabular.copyWith(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: HomigoColors.ink,
                ),
              );
            },
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _DashboardNextCard extends ConsumerWidget {
  const _DashboardNextCard({
    required this.appt,
    required this.lang,
    required this.isOffline,
  });

  final Appointment appt;
  final LanguageCode lang;
  final bool isOffline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isPending = appt.status == AppointmentStatus.pending;
    final String whomText = appt.forWhom == ForWhom.family &&
            appt.familyName != null &&
            appt.familyName!.isNotEmpty
        ? '${HomigoStrings.tr(lang, 'family_member')}: ${appt.familyName}'
        : HomigoStrings.tr(lang, 'myself');

    return HomigoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  appt.patientName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              HomigoStatusPill(status: appt.status.value, lang: lang),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: <Widget>[
              const Icon(LucideIcons.calendar, size: 15, color: HomigoColors.slate),
              const SizedBox(width: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '${appt.date} · ${appt.slotTime}',
                  style: HomigoTypography.tabular.copyWith(
                    color: HomigoColors.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  whomText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          if (isPending) ...<Widget>[
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: HomigoDestructiveButton(
                    label: HomigoStrings.tr(lang, 'decline'),
                    onPressed: isOffline
                        ? null
                        : () => _openDeclineDialog(context, ref),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HomigoPrimaryButton(
                    label: HomigoStrings.tr(lang, 'accept'),
                    onPressed: isOffline
                        ? null
                        : () => ref
                            .read(professionalRepositoryProvider)
                            .acceptAppointment(appt),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDeclineDialog(BuildContext context, WidgetRef ref) async {
    String selected = HomigoConstants.declineReasons.first;
    final String? picked = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocal) {
            return AlertDialog(
              title: Text(HomigoStrings.tr(lang, 'decline_reason')),
              content: DropdownButtonFormField<String>(
                value: selected,
                isExpanded: true,
                items: HomigoConstants.declineReasons
                    .map(
                      (String r) => DropdownMenuItem<String>(
                        value: r,
                        child: Text(r),
                      ),
                    )
                    .toList(),
                onChanged: (String? v) {
                  if (v != null) setLocal(() => selected = v);
                },
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(HomigoStrings.tr(lang, 'cancel')),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(selected),
                  child: Text(HomigoStrings.tr(lang, 'decline')),
                ),
              ],
            );
          },
        );
      },
    );
    if (picked != null) {
      await ref
          .read(professionalRepositoryProvider)
          .declineAppointment(appt: appt, reason: picked);
    }
  }
}
