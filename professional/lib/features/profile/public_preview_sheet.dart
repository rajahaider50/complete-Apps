import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

final AutoDisposeStreamProviderFamily<List<Review>, String>
    proReviewsPreviewProvider = StreamProvider.autoDispose
        .family<List<Review>, String>((Ref ref, String proId) {
  return ref.watch(professionalRepositoryProvider).watchReviews(proId);
});

/// Public-Profile Preview Screen/Sheet ([ADD-11]).
/// Shows the exact patient-facing card & detail layout for the professional.
class PublicPreviewSheet extends ConsumerWidget {
  const PublicPreviewSheet({
    super.key,
    required this.pro,
    required this.lang,
  });

  final Professional pro;
  final LanguageCode lang;

  String _workModeLabel(WorkMode mode) {
    return switch (mode) {
      WorkMode.home => HomigoStrings.tr(lang, 'work_home'),
      WorkMode.clinic => HomigoStrings.tr(lang, 'work_clinic'),
      WorkMode.both => HomigoStrings.tr(lang, 'work_both'),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<Review>> reviewsAsync =
        ref.watch(proReviewsPreviewProvider(pro.id));
    final DateTime nowKarachi = SlotUtils.karachiNow();
    final List<String> todaySlots = SlotUtils.availableSlotsForDate(
      schedule: pro.availability,
      dateYmd: SlotUtils.formatYmd(nowKarachi),
      weekdayIso: nowKarachi.weekday,
      nowKarachi: nowKarachi,
    );

    return Scaffold(
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'public_preview'),
        showBack: true,
      ),
      body: ListView(
        padding: const EdgeInsets.all(HomigoSpacing.screenGutter),
        children: <Widget>[
          // Patient-facing Hero Header Card
          HomigoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: pro.photoUrl.isNotEmpty
                          ? Image.network(
                              pro.photoUrl,
                              width: 82,
                              height: 82,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _avatarFallback(),
                            )
                          : _avatarFallback(),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                pro.fullName,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              if (pro.status == ProfessionalStatus.approved)
                                InkWell(
                                  borderRadius: BorderRadius.circular(999),
                                  onTap: () => _showVerifiedInfo(context),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: HomigoColors.successTint,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          LucideIcons.badgeCheck,
                                          size: 14,
                                          color: HomigoColors.success,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          HomigoStrings.tr(lang, 'verified'),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: HomigoColors.success,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${pro.specialty} · ${pro.city}',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.star,
                                size: 16,
                                color: HomigoColors.star,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                pro.totalRatings > 0
                                    ? '${pro.avgRating.toStringAsFixed(1)} (${pro.totalRatings})'
                                    : '0.0 (0)',
                                style: HomigoTypography.tabular.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: HomigoColors.ink,
                                ),
                              ),
                              if (pro.isDemo) ...<Widget>[
                                const SizedBox(width: 10),
                                HomigoDemoRibbon(
                                  label: HomigoStrings.tr(lang, 'demo_badge'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MetricTile(
                        icon: LucideIcons.briefcase,
                        label: HomigoStrings.tr(lang, 'experience'),
                        value:
                            '${pro.experienceYears} ${HomigoStrings.tr(lang, 'years_short')}',
                      ),
                    ),
                    Expanded(
                      child: _MetricTile(
                        icon: LucideIcons.house,
                        label: HomigoStrings.tr(lang, 'work_mode'),
                        value: _workModeLabel(pro.workMode),
                      ),
                    ),
                    Expanded(
                      child: _MetricTile(
                        icon: LucideIcons.banknote,
                        label: HomigoStrings.tr(lang, 'fee_on_visit'),
                        value: pro.feePKR != null && pro.feePKR! > 0
                            ? '${HomigoStrings.tr(lang, 'pkr')} ${pro.feePKR}'
                            : HomigoStrings.tr(lang, 'fee_on_visit'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (pro.bio != null && pro.bio!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            HomigoCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    HomigoStrings.tr(lang, 'about'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    pro.bio!.trim(),
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 14),
          HomigoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  HomigoStrings.tr(lang, 'available_slots_today'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                if (todaySlots.isEmpty)
                  Text(
                    HomigoStrings.tr(lang, 'no_slots_today'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: todaySlots.take(10).map((String slot) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: HomigoColors.tealTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            slot,
                            style: HomigoTypography.tabular.copyWith(
                              color: HomigoColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 14),
          HomigoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  HomigoStrings.tr(lang, 'reviews'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                reviewsAsync.when(
                  loading: () => const HomigoSkeletonBox(height: 54),
                  error: (Object err, _) => Text(
                    ErrorMapper.localize(err, lang),
                    style: Theme.of(context)
                        .textTheme
                        .bodyMedium
                        ?.copyWith(color: HomigoColors.error),
                  ),
                  data: (List<Review> reviews) {
                    if (reviews.isEmpty) {
                      return Text(
                        HomigoStrings.tr(lang, 'no_reviews'),
                        style: Theme.of(context).textTheme.bodyMedium,
                      );
                    }
                    return Column(
                      children: reviews.map((Review r) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: HomigoColors.bg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Text(
                                      r.patientName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelLarge,
                                    ),
                                    Row(
                                      children: <Widget>[
                                        const Icon(
                                          LucideIcons.star,
                                          size: 14,
                                          color: HomigoColors.star,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${r.stars}.0',
                                          style: HomigoTypography.tabular,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                if (r.comment.trim().isNotEmpty) ...<Widget>[
                                  const SizedBox(height: 4),
                                  Text(
                                    r.comment,
                                    style:
                                        Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showVerifiedInfo(BuildContext context) {
    showHomigoModalSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                LucideIcons.badgeCheck,
                size: 36,
                color: HomigoColors.success,
              ),
              const SizedBox(height: 10),
              Text(
                HomigoStrings.tr(lang, 'verified'),
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              Text(
                HomigoStrings.tr(lang, 'verified_info'),
                textAlign: TextAlign.center,
                style: Theme.of(ctx).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              HomigoPrimaryButton(
                label: HomigoStrings.tr(lang, 'close'),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _avatarFallback() => Container(
        width: 82,
        height: 82,
        color: HomigoColors.tealTint,
        child: const Icon(
          LucideIcons.userRound,
          size: 36,
          color: HomigoColors.primary,
        ),
      );
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Icon(icon, size: 14, color: HomigoColors.primary),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge,
        ),
      ],
    );
  }
}
