import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import 'rating_sheet.dart';

/// Appointment Detail screen showing booking metadata, Call pro, timeline, and rating CTA (P8).
class AppointmentDetailScreen extends ConsumerWidget {
  const AppointmentDetailScreen({
    super.key,
    required this.appointmentId,
  });

  final String appointmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Patient? patient = ref.watch(currentPatientProvider).valueOrNull;
    final List<Appointment> appts =
        ref.watch(patientAppointmentsProvider).valueOrNull ??
            const <Appointment>[];
    final Appointment? appt = appts
        .where((Appointment a) => a.id == appointmentId)
        .firstOrNull;
    final Professional? pro = ref
        .watch(approvedProfessionalsProvider)
        .valueOrNull
        ?.where((Professional p) => p.id == appt?.professionalId)
        .firstOrNull;

    if (appt == null) {
      return Scaffold(
        backgroundColor: HomigoColors.bg,
        appBar: HomigoAppBar(
          title: HomigoStrings.tr(lang, 'appointment_details'),
          showBack: true,
        ),
        body: HomigoEmptyState(
          icon: LucideIcons.calendarX,
          message: HomigoStrings.tr(lang, 'no_appointments'),
        ),
      );
    }

    final bool active = appt.status == AppointmentStatus.pending ||
        appt.status == AppointmentStatus.confirmed;
    final bool canCall = pro != null &&
        (appt.status == AppointmentStatus.pending ||
            appt.status == AppointmentStatus.confirmed ||
            appt.status == AppointmentStatus.completed);

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: appt.bookingId,
        showBack: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
        children: <Widget>[
          HomigoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        appt.professionalName,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    HomigoStatusPill(status: appt.status.value, lang: lang),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${appt.specialty} · ${appt.date} ${appt.slotTime}',
                  style: Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.copyWith(color: HomigoColors.slate),
                ),
                if (appt.notes != null && appt.notes!.trim().isNotEmpty) ...<Widget>[
                  const Divider(height: 20),
                  Text(
                    HomigoStrings.tr(lang, 'patient_notes'),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(appt.notes!),
                ],
                if (appt.cancelReason != null &&
                    appt.cancelReason!.isNotEmpty) ...<Widget>[
                  const Divider(height: 20),
                  Text(
                    '${HomigoStrings.tr(lang, 'cancel_reason')}: ${appt.cancelReason}',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: HomigoColors.error),
                  ),
                ],
                if (appt.declineReason != null &&
                    appt.declineReason!.isNotEmpty) ...<Widget>[
                  const Divider(height: 20),
                  Text(
                    '${HomigoStrings.tr(lang, 'decline_reason')}: ${appt.declineReason}',
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: HomigoColors.error),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (canCall) ...<Widget>[
            HomigoSecondaryButton(
              label: '${HomigoStrings.tr(lang, 'call_pro')} · ${pro.fullName}',
              icon: LucideIcons.phone,
              onPressed: () => NativeBridge.openDialer(pro.phone),
            ),
            const SizedBox(height: 12),
          ],
          if (active) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: HomigoSecondaryButton(
                    label: HomigoStrings.tr(lang, 'reschedule'),
                    onPressed: () => context.push(
                      '/book/${appt.professionalId}',
                      extra: appt,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HomigoDestructiveButton(
                    label: HomigoStrings.tr(lang, 'cancel'),
                    fullWidth: true,
                    onPressed: () async {
                      await ref
                          .read(patientRepositoryProvider)
                          .cancelAppointment(
                            appointment: appt,
                            reason: HomigoConstants.cancelReasons.first,
                          );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (appt.status == AppointmentStatus.completed &&
              appt.rating == null) ...<Widget>[
            HomigoPrimaryButton(
              label: HomigoStrings.tr(lang, 'rate'),
              icon: LucideIcons.star,
              onPressed: () => showRatingSheet(
                context,
                ref: ref,
                appointment: appt,
                patientName: patient?.fullName ?? appt.patientName,
                lang: lang,
              ),
            ),
            const SizedBox(height: 12),
          ],
          HomigoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  HomigoStrings.tr(lang, 'appointment_details'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...appt.statusHistory.map((Map<String, dynamic> entry) {
                  final String st = (entry['status'] as String?) ?? '';
                  final String at = (entry['at'] as String?) ?? '';
                  final String? reason = entry['reason'] as String?;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          LucideIcons.circleCheck,
                          size: 16,
                          color: HomigoColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                st,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              if (reason != null && reason.isNotEmpty)
                                Text(
                                  reason,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              Text(
                                at,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: HomigoColors.slate),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
