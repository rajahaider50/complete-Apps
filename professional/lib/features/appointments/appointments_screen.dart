import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Professional Appointments Management (D7):
/// Tabs: Requests (PENDING) / Upcoming (CONFIRMED) / Past (COMPLETED, CANCELLED, DECLINED).
class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final AsyncValue<List<Appointment>> apptsAsync =
        ref.watch(proAppointmentsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(HomigoStrings.tr(lang, 'nav_appointments')),
        actions: <Widget>[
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
        bottom: TabBar(
          controller: _tabController,
          labelColor: HomigoColors.primary,
          unselectedLabelColor: HomigoColors.slate,
          indicatorColor: HomigoColors.primary,
          tabs: <Tab>[
            Tab(text: HomigoStrings.tr(lang, 'tab_requests')),
            Tab(text: HomigoStrings.tr(lang, 'tab_upcoming')),
            Tab(text: HomigoStrings.tr(lang, 'tab_past')),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          if (isOffline) HomigoOfflineBanner(lang: lang),
          Expanded(
            child: apptsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(HomigoSpacing.screenGutter),
                child: HomigoListSkeleton(count: 3),
              ),
              error: (Object err, _) => HomigoErrorState(
                message: err.toString(),
                retryLabel: HomigoStrings.tr(lang, 'retry'),
                onRetry: () => ref.invalidate(proAppointmentsProvider),
              ),
              data: (List<Appointment> all) {
                final List<Appointment> requests = all
                    .where((Appointment a) =>
                        a.status == AppointmentStatus.pending)
                    .toList();
                final List<Appointment> upcoming = all
                    .where((Appointment a) =>
                        a.status == AppointmentStatus.confirmed)
                    .toList();
                final List<Appointment> past = all
                    .where((Appointment a) =>
                        a.status == AppointmentStatus.completed ||
                        a.status == AppointmentStatus.cancelled ||
                        a.status == AppointmentStatus.declined)
                    .toList();

                return TabBarView(
                  controller: _tabController,
                  children: <Widget>[
                    _buildList(requests, lang, settings, isOffline),
                    _buildList(upcoming, lang, settings, isOffline),
                    _buildList(past, lang, settings, isOffline),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    List<Appointment> items,
    LanguageCode lang,
    AppSettings settings,
    bool isOffline,
  ) {
    if (items.isEmpty) {
      return HomigoEmptyState(
        icon: LucideIcons.calendarX,
        message: HomigoStrings.tr(lang, 'no_appointments'),
      );
    }

    return ListView.builder(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(
        HomigoSpacing.screenGutter,
        HomigoSpacing.screenGutter,
        HomigoSpacing.screenGutter,
        108,
      ),
      itemCount: items.length,
      itemBuilder: (BuildContext context, int i) {
        final Appointment appt = items[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: HomigoSpacing.cardGap),
          child: _AppointmentCard(
            appt: appt,
            lang: lang,
            busy: _busyId == appt.id,
            isOffline: isOffline,
            allowEarlyComplete: settings.allowEarlyComplete,
            onAccept: () => _runAction(
              appt.id,
              () => ref
                  .read(professionalRepositoryProvider)
                  .acceptAppointment(appt),
            ),
            onDecline: () => _promptReason(
              title: HomigoStrings.tr(lang, 'decline_reason'),
              reasons: HomigoConstants.declineReasons,
              confirmLabel: HomigoStrings.tr(lang, 'decline'),
              lang: lang,
              onConfirm: (String reason) => _runAction(
                appt.id,
                () => ref
                    .read(professionalRepositoryProvider)
                    .declineAppointment(appt: appt, reason: reason),
              ),
            ),
            onComplete: () => _handleComplete(appt, settings, lang),
            onCancel: () => _promptReason(
              title: HomigoStrings.tr(lang, 'cancel_reason'),
              reasons: HomigoConstants.cancelReasons,
              confirmLabel: HomigoStrings.tr(lang, 'cancel'),
              lang: lang,
              onConfirm: (String reason) => _runAction(
                appt.id,
                () => ref
                    .read(professionalRepositoryProvider)
                    .cancelAppointment(appt: appt, reason: reason),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _runAction(String id, Future<void> Function() task) async {
    setState(() => _busyId = id);
    try {
      await task();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _handleComplete(
    Appointment appt,
    AppSettings settings,
    LanguageCode lang,
  ) async {
    final bool allowed = SlotUtils.canTransitionAppointment(
      current: appt.status,
      next: AppointmentStatus.completed,
      actorRole: UserRole.professional,
      appointmentDateYmd: appt.date,
      allowEarlyComplete: settings.allowEarlyComplete,
    );
    if (!allowed) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(HomigoStrings.tr(lang, 'early_complete_blocked')),
        ),
      );
      return;
    }
    await _runAction(
      appt.id,
      () => ref.read(professionalRepositoryProvider).completeAppointment(appt),
    );
  }

  Future<void> _promptReason({
    required String title,
    required List<String> reasons,
    required String confirmLabel,
    required LanguageCode lang,
    required Future<void> Function(String) onConfirm,
  }) async {
    String selected = reasons.first;
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext ctx, StateSetter setLocal) {
            return AlertDialog(
              title: Text(title),
              content: DropdownButtonFormField<String>(
                value: selected,
                isExpanded: true,
                items: reasons
                    .map(
                      (String r) => DropdownMenuItem<String>(
                        value: r,
                        child: Text(r),
                      ),
                    )
                    .toList(),
                onChanged: (String? val) {
                  if (val != null) setLocal(() => selected = val);
                },
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(HomigoStrings.tr(lang, 'back')),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(selected),
                  child: Text(confirmLabel),
                ),
              ],
            );
          },
        );
      },
    );
    if (result != null) {
      await onConfirm(result);
    }
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appt,
    required this.lang,
    required this.busy,
    required this.isOffline,
    required this.allowEarlyComplete,
    required this.onAccept,
    required this.onDecline,
    required this.onComplete,
    required this.onCancel,
  });

  final Appointment appt;
  final LanguageCode lang;
  final bool busy;
  final bool isOffline;
  final bool allowEarlyComplete;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final String whomText = appt.forWhom == ForWhom.family &&
            appt.familyName != null &&
            appt.familyName!.isNotEmpty
        ? '${HomigoStrings.tr(lang, 'family_member')} · ${appt.familyName}'
        : HomigoStrings.tr(lang, 'myself');

    return HomigoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      appt.patientName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Text(
                        appt.bookingId,
                        style: HomigoTypography.tabular.copyWith(
                          fontSize: 12,
                          color: HomigoColors.slate,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              HomigoStatusPill(status: appt.status.value, lang: lang),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Icon(LucideIcons.calendar, size: 15, color: HomigoColors.primary),
              const SizedBox(width: 6),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  '${appt.date} · ${appt.slotTime}',
                  style: HomigoTypography.tabular.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  whomText,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          if (appt.medicalNotes != null &&
              appt.medicalNotes!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: HomigoColors.tealTint,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${HomigoStrings.tr(lang, 'medical_notes')}: ${appt.medicalNotes}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: HomigoColors.ink,
                    ),
              ),
            ),
          ],
          if (appt.notes != null && appt.notes!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '${HomigoStrings.tr(lang, 'patient_notes')}: ${appt.notes}',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          if (appt.status == AppointmentStatus.pending) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: HomigoDestructiveButton(
                    label: HomigoStrings.tr(lang, 'decline'),
                    onPressed: busy || isOffline ? null : onDecline,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HomigoPrimaryButton(
                    label: HomigoStrings.tr(lang, 'accept'),
                    loading: busy,
                    onPressed: busy || isOffline ? null : onAccept,
                  ),
                ),
              ],
            ),
          ] else if (appt.status == AppointmentStatus.confirmed) ...<Widget>[
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: HomigoDestructiveButton(
                    label: HomigoStrings.tr(lang, 'cancel'),
                    onPressed: busy || isOffline ? null : onCancel,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: HomigoPrimaryButton(
                    label: HomigoStrings.tr(lang, 'mark_completed'),
                    icon: LucideIcons.circleCheck,
                    loading: busy,
                    onPressed: busy || isOffline ? null : onComplete,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
