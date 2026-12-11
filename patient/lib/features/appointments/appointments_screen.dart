import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import 'rating_sheet.dart';

/// Patient Appointments Screen with Upcoming / Past / Cancelled tabs (P8).
class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  Future<void> _confirmCancel(Appointment appt, LanguageCode lang) async {
    String selectedReason = HomigoConstants.cancelReasons.first;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext sCtx, StateSetter setModalState) => AlertDialog(
          title: Text(HomigoStrings.tr(lang, 'cancel_confirm_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: HomigoConstants.cancelReasons.map((String reason) {
              return RadioListTile<String>(
                title: Text(reason),
                value: reason,
                groupValue: selectedReason,
                onChanged: (String? v) {
                  if (v != null) setModalState(() => selectedReason = v);
                },
              );
            }).toList(),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(HomigoStrings.tr(lang, 'close')),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                HomigoStrings.tr(lang, 'cancel_appointment'),
                style: const TextStyle(color: HomigoColors.error),
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await ref.read(patientRepositoryProvider).cancelAppointment(
            appointment: appt,
            reason: selectedReason,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(HomigoStrings.tr(lang, 'appointment_cancelled_msg')),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final Patient? patient = ref.watch(currentPatientProvider).valueOrNull;
    final AsyncValue<List<Appointment>> apptsAsync =
        ref.watch(patientAppointmentsProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: HomigoColors.bg,
        appBar: AppBar(
          title: Text(HomigoStrings.tr(lang, 'nav_appointments')),
          bottom: TabBar(
            tabs: <Widget>[
              Tab(text: HomigoStrings.tr(lang, 'tab_upcoming')),
              Tab(text: HomigoStrings.tr(lang, 'tab_past')),
              Tab(text: HomigoStrings.tr(lang, 'tab_cancelled')),
            ],
          ),
        ),
        body: Column(
          children: <Widget>[
            if (offline) HomigoOfflineBanner(lang: lang),
            Expanded(
              child: apptsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.all(20),
                  child: HomigoListSkeleton(count: 4),
                ),
                error: (Object err, _) => HomigoErrorState(
                  message: ErrorMapper.localize(err, lang),
                  retryLabel: HomigoStrings.tr(lang, 'retry'),
                  onRetry: () => ref.invalidate(patientAppointmentsProvider),
                ),
                data: (List<Appointment> all) {
                  final List<Appointment> upcoming = all
                      .where((Appointment a) =>
                          a.status == AppointmentStatus.pending ||
                          a.status == AppointmentStatus.confirmed)
                      .toList();
                  final List<Appointment> past = all
                      .where((Appointment a) =>
                          a.status == AppointmentStatus.completed)
                      .toList();
                  final List<Appointment> cancelled = all
                      .where((Appointment a) =>
                          a.status == AppointmentStatus.cancelled ||
                          a.status == AppointmentStatus.declined)
                      .toList();

                  return TabBarView(
                    children: <Widget>[
                      _ApptListTab(
                        items: upcoming,
                        lang: lang,
                        offline: offline,
                        patientName: patient?.fullName ?? 'Patient',
                        onCancel: (Appointment a) => _confirmCancel(a, lang),
                        onRate: (Appointment a) => showRatingSheet(
                          context,
                          ref: ref,
                          appointment: a,
                          patientName: patient?.fullName ?? 'Patient',
                          lang: lang,
                        ),
                      ),
                      _ApptListTab(
                        items: past,
                        lang: lang,
                        offline: offline,
                        patientName: patient?.fullName ?? 'Patient',
                        onCancel: (Appointment a) => _confirmCancel(a, lang),
                        onRate: (Appointment a) => showRatingSheet(
                          context,
                          ref: ref,
                          appointment: a,
                          patientName: patient?.fullName ?? 'Patient',
                          lang: lang,
                        ),
                      ),
                      _ApptListTab(
                        items: cancelled,
                        lang: lang,
                        offline: offline,
                        patientName: patient?.fullName ?? 'Patient',
                        onCancel: (Appointment a) => _confirmCancel(a, lang),
                        onRate: (Appointment a) => showRatingSheet(
                          context,
                          ref: ref,
                          appointment: a,
                          patientName: patient?.fullName ?? 'Patient',
                          lang: lang,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApptListTab extends StatelessWidget {
  const _ApptListTab({
    required this.items,
    required this.lang,
    required this.offline,
    required this.patientName,
    required this.onCancel,
    required this.onRate,
  });

  final List<Appointment> items;
  final LanguageCode lang;
  final bool offline;
  final String patientName;
  final ValueChanged<Appointment> onCancel;
  final ValueChanged<Appointment> onRate;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return HomigoEmptyState(
        icon: LucideIcons.calendarX,
        message: HomigoStrings.tr(lang, 'no_appointments'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (BuildContext ctx, int i) {
        final Appointment a = items[i];
        final bool active = a.status == AppointmentStatus.pending ||
            a.status == AppointmentStatus.confirmed;
        final bool canRate =
            a.status == AppointmentStatus.completed && a.rating == null;

        return HomigoCard(
          onTap: () => ctx.push('/appointment/${a.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (a.proUnavailable && active) ...<Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: HomigoColors.errorTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.triangleAlert,
                        size: 16,
                        color: HomigoColors.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          HomigoStrings.tr(lang, 'pro_unavailable_banner'),
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                color: HomigoColors.error,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      a.professionalName,
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                  ),
                  HomigoStatusPill(status: a.status.value, lang: lang),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '${a.specialty} · ${a.bookingId}',
                style: Theme.of(ctx)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: HomigoColors.slate),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  const Icon(LucideIcons.calendarClock,
                      size: 15, color: HomigoColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    '${a.date} · ${a.slotTime}',
                    style: HomigoTypography.tabular.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              if (a.rating != null) ...<Widget>[
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    ...List<Widget>.generate(
                      a.rating!.stars,
                      (_) => const Icon(
                        LucideIcons.star,
                        size: 14,
                        color: HomigoColors.warning,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        a.rating!.comment,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
              if (active || canRate) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    if (active && !a.proUnavailable) ...<Widget>[
                      Expanded(
                        child: HomigoSecondaryButton(
                          label: HomigoStrings.tr(lang, 'reschedule'),
                          onPressed: offline
                              ? null
                              : () => ctx.push(
                                    '/book/${a.professionalId}',
                                    extra: a,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    if (active)
                      Expanded(
                        child: HomigoDestructiveButton(
                          label: HomigoStrings.tr(lang, 'cancel'),
                          fullWidth: true,
                          onPressed: offline ? null : () => onCancel(a),
                        ),
                      ),
                    if (canRate)
                      Expanded(
                        child: HomigoPrimaryButton(
                          label: HomigoStrings.tr(lang, 'rate'),
                          icon: LucideIcons.star,
                          onPressed: offline ? null : () => onRate(a),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
