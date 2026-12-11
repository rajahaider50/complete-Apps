import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../emergency/emergency_sheet.dart';

/// Patient Home dashboard (P4): greeting, search, specialty chips, promo banner,
/// Top Rated, Available Today, Emergency button [ADD-01], and Coming Soon [ADD-14].
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  static const List<({String label, IconData icon})> _quickSpecialties =
      <({String label, IconData icon})>[
    (label: 'General Physician', icon: LucideIcons.stethoscope),
    (label: 'General Nurse', icon: LucideIcons.heartPulse),
    (label: 'Sports Physio', icon: LucideIcons.activity),
    (label: 'Pediatrician', icon: LucideIcons.baby),
    (label: 'Cardiologist', icon: LucideIcons.heart),
    (label: 'Midwife', icon: LucideIcons.userCheck),
  ];

  void _openComingSoonModal(BuildContext context, LanguageCode lang) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(HomigoStrings.tr(lang, 'coming_soon_modal_title')),
        content: Text(HomigoStrings.tr(lang, 'coming_soon_modal_body')),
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
    final Patient? patient = ref.watch(currentPatientProvider).valueOrNull;
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AsyncValue<List<Professional>> prosAsync =
        ref.watch(approvedProfessionalsProvider);
    final Map<String, bool> presence =
        ref.watch(onlinePresenceProvider).valueOrNull ??
            const <String, bool>{};
    final int unreadCount = (ref.watch(patientNotificationsProvider).valueOrNull ??
            const <AppNotification>[])
        .where((AppNotification n) => !n.read)
        .length;

    final String firstName =
        (patient?.fullName.trim().split(' ').firstOrNull ?? '').isEmpty
            ? 'Guest'
            : patient!.fullName.trim().split(' ').first;

    final DateTime nowKarachi = SlotUtils.karachiNow();
    final String todayYmd = SlotUtils.formatYmd(nowKarachi);

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            if (offline) HomigoOfflineBanner(lang: lang),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  ref.invalidate(approvedProfessionalsProvider);
                },
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
                  children: <Widget>[
                    // Top header bar
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${HomigoStrings.tr(lang, 'greeting')}, $firstName',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: <Widget>[
                                  const Icon(
                                    LucideIcons.mapPin,
                                    size: 13,
                                    color: HomigoColors.primary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    patient?.city ?? 'Lahore',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: HomigoColors.slate),
                                  ),
                                  const SizedBox(width: 8),
                                  HomigoDemoRibbon(
                                    label:
                                        HomigoStrings.tr(lang, 'demo_badge'),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        HomigoLanguageToggle(
                          current: lang,
                          onChanged: (LanguageCode next) => ref
                              .read(languageProvider.notifier)
                              .setLanguage(next),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: HomigoStrings.tr(lang, 'notifications'),
                          onPressed: () => context.push('/notifications'),
                          icon: Stack(
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              const Icon(
                                LucideIcons.bell,
                                size: 22,
                                color: HomigoColors.ink,
                              ),
                              if (unreadCount > 0)
                                PositionedDirectional(
                                  end: -2,
                                  top: -2,
                                  child: Container(
                                    width: 9,
                                    height: 9,
                                    decoration: const BoxDecoration(
                                      color: HomigoColors.error,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Compact Emergency button [ADD-01]
                    InkWell(
                      borderRadius:
                          BorderRadius.circular(HomigoSpacing.radiusCard),
                      onTap: () => showEmergencySheet(
                        context,
                        lang: lang,
                        emergencyNumber: settings.emergencyNumber,
                        emergencyContact: patient?.emergencyContact,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: HomigoColors.errorTint,
                          borderRadius:
                              BorderRadius.circular(HomigoSpacing.radiusCard),
                          border: Border.all(
                            color: HomigoColors.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: <Widget>[
                            const Icon(
                              LucideIcons.triangleAlert,
                              size: 18,
                              color: HomigoColors.error,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                HomigoStrings.tr(lang, 'emergency_banner_btn'),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelLarge
                                    ?.copyWith(color: HomigoColors.error),
                              ),
                            ),
                            const Icon(
                              LucideIcons.phoneCall,
                              size: 16,
                              color: HomigoColors.error,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Tappable search bar -> P5 focused
                    HomigoCard(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 14),
                      onTap: () {
                        ref.read(presetSpecialtyFilterProvider.notifier).state =
                            null;
                        ref.read(focusSearchOnOpenProvider.notifier).state =
                            true;
                        context.go('/professionals');
                      },
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.search,
                            size: 20,
                            color: HomigoColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              HomigoStrings.tr(lang, 'home_search_hint'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(color: HomigoColors.slate),
                            ),
                          ),
                          const Icon(
                            LucideIcons.slidersHorizontal,
                            size: 18,
                            color: HomigoColors.slate,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Local Promo Banner card
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(
                        height: 152,
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            Image.asset(
                              'assets/images/home_promo_banner.jpg',
                              fit: BoxFit.cover,
                              semanticLabel:
                                  HomigoStrings.tr(lang, 'home_banner_title'),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: AlignmentDirectional.centerStart,
                                  end: AlignmentDirectional.centerEnd,
                                  colors: <Color>[
                                    HomigoColors.primary
                                        .withValues(alpha: 0.90),
                                    HomigoColors.primary
                                        .withValues(alpha: 0.35),
                                  ],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(18),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Text(
                                    HomigoStrings.tr(lang, 'home_banner_title'),
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(color: Colors.white),
                                  ),
                                  const SizedBox(height: 6),
                                  SizedBox(
                                    width: 230,
                                    child: Text(
                                      HomigoStrings.tr(lang, 'home_banner_sub'),
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: Colors.white
                                                .withValues(alpha: 0.92),
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Specialty horizontal chips
                    Text(
                      HomigoStrings.tr(lang, 'home_specialties'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _quickSpecialties.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (BuildContext ctx, int i) {
                          final item = _quickSpecialties[i];
                          return HomigoFilterChip(
                            label: item.label,
                            icon: item.icon,
                            selected: false,
                            onTap: () {
                              ref
                                  .read(presetSpecialtyFilterProvider.notifier)
                                  .state = item.label;
                              ref
                                  .read(focusSearchOnOpenProvider.notifier)
                                  .state = false;
                              context.go('/professionals');
                            },
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Top Rated & Available Today from Firestore stream
                    prosAsync.when(
                      loading: () => const HomigoListSkeleton(count: 3),
                      error: (Object err, _) => HomigoErrorState(
                        message: ErrorMapper.localize(err, lang),
                        retryLabel: HomigoStrings.tr(lang, 'retry'),
                        onRetry: () =>
                            ref.invalidate(approvedProfessionalsProvider),
                      ),
                      data: (List<Professional> pros) {
                        if (pros.isEmpty) {
                          return HomigoEmptyState(
                            icon: LucideIcons.stethoscope,
                            message: HomigoStrings.tr(lang, 'no_pros'),
                          );
                        }

                        final List<Professional> topRated =
                            List<Professional>.from(pros)
                              ..sort((Professional a, Professional b) =>
                                  b.avgRating.compareTo(a.avgRating));

                        final List<Professional> availToday = pros
                            .where((Professional p) =>
                                p.acceptingBookings &&
                                SlotUtils.availableSlotsForDate(
                                  schedule: p.availability,
                                  dateYmd: todayYmd,
                                  weekdayIso: nowKarachi.weekday,
                                  nowKarachi: nowKarachi,
                                ).isNotEmpty)
                            .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(
                                  HomigoStrings.tr(lang, 'top_rated'),
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                TextButton(
                                  onPressed: () {
                                    ref
                                        .read(presetSpecialtyFilterProvider
                                            .notifier)
                                        .state = null;
                                    context.go('/professionals');
                                  },
                                  child:
                                      Text(HomigoStrings.tr(lang, 'home_see_all')),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 174,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: topRated.take(6).length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (BuildContext ctx, int i) {
                                  final Professional p = topRated[i];
                                  final bool isOnline = presence[p.id] == true;
                                  return SizedBox(
                                    width: 210,
                                    child: HomigoCard(
                                      onTap: () => context.push('/pro/${p.id}'),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Row(
                                            children: <Widget>[
                                              _ProHeroThumb(
                                                pro: p,
                                                size: 46,
                                                isOnline: isOnline,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: <Widget>[
                                                    Text(
                                                      p.fullName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelLarge,
                                                    ),
                                                    Text(
                                                      p.specialty,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall
                                                          ?.copyWith(
                                                            color:
                                                                HomigoColors.slate,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                          const Spacer(),
                                          Row(
                                            children: <Widget>[
                                              const Icon(
                                                LucideIcons.star,
                                                size: 15,
                                                color: HomigoColors.warning,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                p.totalRatings > 0
                                                    ? '${p.avgRating.toStringAsFixed(1)} (${p.totalRatings})'
                                                    : 'New',
                                                style: HomigoTypography.tabular
                                                    .copyWith(fontSize: 13),
                                              ),
                                              const Spacer(),
                                              Text(
                                                p.feePKR != null
                                                    ? '${HomigoStrings.tr(lang, 'pkr')} ${p.feePKR}'
                                                    : HomigoStrings.tr(
                                                        lang, 'fee_on_visit'),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: HomigoColors.primary,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              HomigoStrings.tr(lang, 'available_today'),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            if (availToday.isEmpty)
                              HomigoCard(
                                child: Text(
                                  HomigoStrings.tr(lang, 'no_slots_today'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: HomigoColors.slate),
                                ),
                              )
                            else
                              ...availToday.take(5).map((Professional p) {
                                final bool isOnline = presence[p.id] == true;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: HomigoCard(
                                    onTap: () => context.push('/pro/${p.id}'),
                                    child: Row(
                                      children: <Widget>[
                                        _ProHeroThumb(
                                          pro: p,
                                          size: 52,
                                          isOnline: isOnline,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: <Widget>[
                                              Row(
                                                children: <Widget>[
                                                  Expanded(
                                                    child: Text(
                                                      p.fullName,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .titleMedium,
                                                    ),
                                                  ),
                                                  const Icon(
                                                    LucideIcons.badgeCheck,
                                                    size: 16,
                                                    color: HomigoColors.primary,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${p.specialty} · ${p.city}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color: HomigoColors.slate,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: HomigoColors.successTint,
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: Text(
                                            p.feePKR != null
                                                ? '${HomigoStrings.tr(lang, 'pkr')} ${p.feePKR}'
                                                : HomigoStrings.tr(
                                                    lang, 'fee_on_visit'),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: HomigoColors.success,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                          ],
                        );
                      },
                    ),

                    const SizedBox(height: 18),
                    // Messages preview shortcut (P11)
                    HomigoCard(
                      color: HomigoColors.tealTint,
                      onTap: () => context.push('/chat'),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.messageSquare,
                            size: 22,
                            color: HomigoColors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  HomigoStrings.tr(lang, 'nav_chat'),
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                                Text(
                                  HomigoStrings.tr(lang, 'chat_demo_banner'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: HomigoColors.slate),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            lang == LanguageCode.ur
                                ? LucideIcons.arrowLeft
                                : LucideIcons.arrowRight,
                            size: 18,
                            color: HomigoColors.primary,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Coming Soon tiles [ADD-14]
                    Text(
                      HomigoStrings.tr(lang, 'coming_soon_section'),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 10),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.55,
                      children: <Widget>[
                        _ComingSoonTile(
                          icon: LucideIcons.flaskConical,
                          title: HomigoStrings.tr(lang, 'coming_lab'),
                          badge: HomigoStrings.tr(lang, 'coming_soon'),
                          onTap: () => _openComingSoonModal(context, lang),
                        ),
                        _ComingSoonTile(
                          icon: LucideIcons.pill,
                          title: HomigoStrings.tr(lang, 'coming_pharmacy'),
                          badge: HomigoStrings.tr(lang, 'coming_soon'),
                          onTap: () => _openComingSoonModal(context, lang),
                        ),
                        _ComingSoonTile(
                          icon: LucideIcons.briefcaseMedical,
                          title: HomigoStrings.tr(lang, 'coming_equipment'),
                          badge: HomigoStrings.tr(lang, 'coming_soon'),
                          onTap: () => _openComingSoonModal(context, lang),
                        ),
                        _ComingSoonTile(
                          icon: LucideIcons.hospital,
                          title: HomigoStrings.tr(lang, 'coming_hospital'),
                          badge: HomigoStrings.tr(lang, 'coming_soon'),
                          onTap: () => _openComingSoonModal(context, lang),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProHeroThumb extends StatelessWidget {
  const _ProHeroThumb({
    required this.pro,
    required this.size,
    required this.isOnline,
  });

  final Professional pro;
  final double size;
  final bool isOnline;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Hero(
          tag: 'pro_avatar_${pro.id}',
          child: ClipOval(
            child: pro.photoUrl.isNotEmpty
                ? Image.network(
                    CloudinaryUrl.avatar256(pro.photoUrl),
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _FallbackAvatar(size: size),
                  )
                : _FallbackAvatar(size: size),
          ),
        ),
        if (isOnline)
          PositionedDirectional(
            end: 0,
            bottom: 0,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: HomigoColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
              ),
            ),
          ),
      ],
    );
  }
}

class _FallbackAvatar extends StatelessWidget {
  const _FallbackAvatar({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: HomigoColors.tealTint,
      alignment: Alignment.center,
      child: Icon(
        LucideIcons.stethoscope,
        size: size * 0.45,
        color: HomigoColors.primary,
      ),
    );
  }
}

class _ComingSoonTile extends StatelessWidget {
  const _ComingSoonTile({
    required this.icon,
    required this.title,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return HomigoCard(
      padding: const EdgeInsets.all(12),
      color: HomigoColors.surface,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 20, color: HomigoColors.slate),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: HomigoColors.line,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badge,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: HomigoColors.slate,
                      ),
                ),
              ),
            ],
          ),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: HomigoColors.slate,
                ),
          ),
        ],
      ),
    );
  }
}
