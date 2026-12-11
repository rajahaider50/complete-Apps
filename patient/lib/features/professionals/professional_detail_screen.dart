import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

final StreamProviderFamily<Professional?, String> _proDetailProvider =
    StreamProvider.family<Professional?, String>((Ref ref, String id) {
  return ref.watch(patientRepositoryProvider).watchProfessional(id);
});

final StreamProviderFamily<List<Review>, String> _proReviewsProvider =
    StreamProvider.family<List<Review>, String>((Ref ref, String id) {
  return ref.watch(patientRepositoryProvider).watchReviewsForPro(id);
});

final StreamProviderFamily<Map<String, Set<String>>, String>
    _proLocksProvider =
    StreamProvider.family<Map<String, Set<String>>, String>((Ref ref, String id) {
  return ref.watch(patientRepositoryProvider).watchSlotLocksByDate(id);
});

/// Patient Professional Detail Screen (P6): Hero portrait, Verified info sheet,
/// live today slots, reviews, privacy-gated Call button, Share, and Book CTA.
class ProfessionalDetailScreen extends ConsumerWidget {
  const ProfessionalDetailScreen({
    super.key,
    required this.professionalId,
  });

  final String professionalId;

  String _workModeLabel(LanguageCode lang, WorkMode mode) => switch (mode) {
        WorkMode.home => HomigoStrings.tr(lang, 'work_home'),
        WorkMode.clinic => HomigoStrings.tr(lang, 'work_clinic'),
        WorkMode.both => HomigoStrings.tr(lang, 'work_both'),
      };

  void _showVerifiedModal(BuildContext context, LanguageCode lang) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(HomigoStrings.tr(lang, 'verified_modal_title')),
        content: Text(HomigoStrings.tr(lang, 'verified_info')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(HomigoStrings.tr(lang, 'close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final AsyncValue<Professional?> proAsync =
        ref.watch(_proDetailProvider(professionalId));
    final List<Review> reviews =
        ref.watch(_proReviewsProvider(professionalId)).valueOrNull ??
            const <Review>[];
    final Map<String, Set<String>> locksByDate =
        ref.watch(_proLocksProvider(professionalId)).valueOrNull ??
            const <String, Set<String>>{};
    final Map<String, bool> presence =
        ref.watch(onlinePresenceProvider).valueOrNull ??
            const <String, bool>{};
    final List<Appointment> myAppointments =
        ref.watch(patientAppointmentsProvider).valueOrNull ??
            const <Appointment>[];

    final bool hasBookedWithPro = myAppointments.any(
      (Appointment a) =>
          a.professionalId == professionalId &&
          (a.status == AppointmentStatus.pending ||
              a.status == AppointmentStatus.confirmed ||
              a.status == AppointmentStatus.completed),
    );

    return proAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (Object err, _) => Scaffold(
        appBar: HomigoAppBar(
          title: HomigoStrings.tr(lang, 'nav_professionals'),
          showBack: true,
        ),
        body: HomigoErrorState(
          message: ErrorMapper.localize(err, lang),
          retryLabel: HomigoStrings.tr(lang, 'retry'),
          onRetry: () => ref.invalidate(_proDetailProvider(professionalId)),
        ),
      ),
      data: (Professional? pro) {
        if (pro == null || pro.status != ProfessionalStatus.approved) {
          return Scaffold(
            backgroundColor: HomigoColors.bg,
            appBar: HomigoAppBar(
              title: HomigoStrings.tr(lang, 'nav_professionals'),
              showBack: true,
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: HomigoEmptyState(
                  icon: LucideIcons.ban,
                  message:
                      '${HomigoStrings.tr(lang, 'pro_unavailable_title')}\n${HomigoStrings.tr(lang, 'pro_unavailable_body')}',
                ),
              ),
            ),
          );
        }

        final DateTime nowKarachi = SlotUtils.karachiNow();
        final String todayYmd = SlotUtils.formatYmd(nowKarachi);
        final List<String> todaySlots = SlotUtils.availableSlotsForDate(
          schedule: pro.availability,
          dateYmd: todayYmd,
          weekdayIso: nowKarachi.weekday,
          lockedSlotTimes: locksByDate[todayYmd] ?? const <String>{},
          nowKarachi: nowKarachi,
        );
        final bool isOnline = presence[pro.id] == true;

        return Scaffold(
          backgroundColor: HomigoColors.bg,
          appBar: HomigoAppBar(
            title: pro.fullName,
            showBack: true,
            actions: <Widget>[
              IconButton(
                tooltip: HomigoStrings.tr(lang, 'share_pro'),
                onPressed: () {
                  NativeBridge.shareText(
                    '${pro.fullName} (${pro.specialty}, ${pro.city}) on HOMIGO CARE (Prototype Demo).',
                  );
                },
                icon: const Icon(LucideIcons.share2, size: 20),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              decoration: const BoxDecoration(
                color: HomigoColors.surface,
                border: Border(top: BorderSide(color: HomigoColors.line)),
              ),
              child: Row(
                children: <Widget>[
                  if (hasBookedWithPro) ...<Widget>[
                    HomigoSecondaryButton(
                      label: HomigoStrings.tr(lang, 'call_pro'),
                      icon: LucideIcons.phone,
                      fullWidth: false,
                      onPressed: () => NativeBridge.openDialer(pro.phone),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: HomigoPrimaryButton(
                      label: pro.acceptingBookings
                          ? HomigoStrings.tr(lang, 'book')
                          : HomigoStrings.tr(lang, 'pro_not_accepting'),
                      icon: LucideIcons.calendarPlus,
                      onPressed: pro.acceptingBookings
                          ? () => context.push('/book/${pro.id}')
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: <Widget>[
              HomigoHeroCard(
                child: Row(
                  children: <Widget>[
                    Hero(
                      tag: 'pro_avatar_${pro.id}',
                      child: ClipOval(
                        child: pro.photoUrl.isNotEmpty
                            ? Image.network(
                                CloudinaryUrl.avatar256(pro.photoUrl),
                                width: 76,
                                height: 76,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _heroFallback(),
                              )
                            : _heroFallback(),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            pro.fullName,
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
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: <Widget>[
                              InkWell(
                                onTap: () => _showVerifiedModal(context, lang),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Icon(
                                        LucideIcons.badgeCheck,
                                        size: 14,
                                        color: Colors.white,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        HomigoStrings.tr(lang, 'verified'),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (isOnline)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: HomigoColors.successTint,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    HomigoStrings.tr(lang, 'online_now'),
                                    style: const TextStyle(
                                      color: HomigoColors.success,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Metrics summary row
              Row(
                children: <Widget>[
                  Expanded(
                    child: _StatTile(
                      icon: LucideIcons.star,
                      iconColor: HomigoColors.warning,
                      value: pro.totalRatings > 0
                          ? '${pro.avgRating.toStringAsFixed(1)} (${pro.totalRatings})'
                          : 'New',
                      label: HomigoStrings.tr(lang, 'stat_rating'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: LucideIcons.briefcase,
                      iconColor: HomigoColors.primary,
                      value:
                          '${pro.experienceYears} ${HomigoStrings.tr(lang, 'years_short')}',
                      label: HomigoStrings.tr(lang, 'experience'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatTile(
                      icon: LucideIcons.banknote,
                      iconColor: HomigoColors.success,
                      value: pro.feePKR != null
                          ? '${HomigoStrings.tr(lang, 'pkr')} ${pro.feePKR}'
                          : HomigoStrings.tr(lang, 'fee_on_visit'),
                      label: HomigoStrings.tr(lang, 'work_mode'),
                      subValue: _workModeLabel(lang, pro.workMode),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (!hasBookedWithPro) ...<Widget>[
                HomigoCard(
                  color: HomigoColors.tealTint,
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        LucideIcons.lock,
                        size: 18,
                        color: HomigoColors.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          HomigoStrings.tr(lang, 'phone_hidden_note'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // About + licence
              HomigoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      HomigoStrings.tr(lang, 'about'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      (pro.bio != null && pro.bio!.trim().isNotEmpty)
                          ? pro.bio!.trim()
                          : '${pro.specialty} providing calm home visits in ${pro.city}.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    if (pro.licenseNo != null &&
                        pro.licenseNo!.trim().isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        '${HomigoStrings.tr(lang, 'license_no')}: ${pro.licenseNo}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: HomigoColors.slate,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Today's available slots preview
              HomigoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      HomigoStrings.tr(lang, 'available_slots_today'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    if (!pro.acceptingBookings)
                      Text(
                        HomigoStrings.tr(lang, 'pro_not_accepting'),
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: HomigoColors.warning),
                      )
                    else if (todaySlots.isEmpty)
                      Text(
                        HomigoStrings.tr(lang, 'no_slots_today'),
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: HomigoColors.slate),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: todaySlots
                            .take(8)
                            .map(
                              (String slot) => ActionChip(
                                label: Text(slot),
                                onPressed: () =>
                                    context.push('/book/${pro.id}'),
                              ),
                            )
                            .toList(),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Reviews section
              HomigoCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      HomigoStrings.tr(lang, 'reviews'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    if (reviews.isEmpty)
                      Text(
                        HomigoStrings.tr(lang, 'no_reviews'),
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: HomigoColors.slate),
                      )
                    else
                      ...reviews.map((Review r) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      r.patientName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge,
                                    ),
                                  ),
                                  Row(
                                    children: List<Widget>.generate(
                                      r.stars,
                                      (_) => const Icon(
                                        LucideIcons.star,
                                        size: 14,
                                        color: HomigoColors.warning,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (r.comment.trim().isNotEmpty) ...<Widget>[
                                const SizedBox(height: 4),
                                Text(
                                  r.comment,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: HomigoColors.slate),
                                ),
                              ],
                              const Divider(height: 16),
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
      },
    );
  }

  Widget _heroFallback() {
    return Container(
      width: 76,
      height: 76,
      color: Colors.white.withValues(alpha: 0.2),
      alignment: Alignment.center,
      child: const Icon(
        LucideIcons.stethoscope,
        size: 32,
        color: Colors.white,
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
    this.subValue,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;
  final String? subValue;

  @override
  Widget build(BuildContext context) {
    return HomigoCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Text(
            subValue ?? label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: HomigoColors.slate),
          ),
        ],
      ),
    );
  }
}
