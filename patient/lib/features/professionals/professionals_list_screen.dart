import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

enum _ProSort { rating, experience, name }

enum _AvailFilter { any, today, thisWeek }

/// Approved Professionals List + Search + Filters + Sort (P5).
class ProfessionalsListScreen extends ConsumerStatefulWidget {
  const ProfessionalsListScreen({super.key});

  @override
  ConsumerState<ProfessionalsListScreen> createState() =>
      _ProfessionalsListScreenState();
}

class _ProfessionalsListScreenState
    extends ConsumerState<ProfessionalsListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  final Set<String> _selectedSpecialties = <String>{};
  String? _selectedCity;
  double _minRating = 0;
  _AvailFilter _availFilter = _AvailFilter.any;
  _ProSort _sort = _ProSort.rating;

  static final List<String> _allSpecialties = <String>[
    for (final List<String> list in HomigoConstants.specialtiesByType.values)
      ...list,
  ];

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _consumeNavigationPresets() {
    final String? presetSpec = ref.read(presetSpecialtyFilterProvider);
    final bool shouldFocus = ref.read(focusSearchOnOpenProvider);
    if (presetSpec != null || shouldFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (presetSpec != null) {
          setState(() {
            _selectedSpecialties
              ..clear()
              ..add(presetSpec);
          });
          ref.read(presetSpecialtyFilterProvider.notifier).state = null;
        }
        if (shouldFocus) {
          _searchFocus.requestFocus();
          ref.read(focusSearchOnOpenProvider.notifier).state = false;
        }
      });
    }
  }

  void _resetFilters() {
    setState(() {
      _searchCtrl.clear();
      _selectedSpecialties.clear();
      _selectedCity = null;
      _minRating = 0;
      _availFilter = _AvailFilter.any;
      _sort = _ProSort.rating;
    });
  }

  bool _isAvailableToday(Professional p, DateTime nowKarachi) {
    if (!p.acceptingBookings) return false;
    final String ymd = SlotUtils.formatYmd(nowKarachi);
    return SlotUtils.availableSlotsForDate(
      schedule: p.availability,
      dateYmd: ymd,
      weekdayIso: nowKarachi.weekday,
      nowKarachi: nowKarachi,
    ).isNotEmpty;
  }

  bool _isAvailableThisWeek(Professional p, DateTime nowKarachi) {
    if (!p.acceptingBookings) return false;
    final List<DateTime> days = SlotUtils.next14Days(nowKarachi).take(7).toList();
    for (final DateTime dt in days) {
      final String ymd = SlotUtils.formatYmd(dt);
      if (SlotUtils.availableSlotsForDate(
        schedule: p.availability,
        dateYmd: ymd,
        weekdayIso: dt.weekday,
        nowKarachi: nowKarachi,
      ).isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  void _openFilterSheet(LanguageCode lang) {
    final Set<String> tempSpecs = Set<String>.from(_selectedSpecialties);
    String? tempCity = _selectedCity;
    double tempMinRating = _minRating;
    _AvailFilter tempAvail = _availFilter;
    _ProSort tempSort = _sort;

    showHomigoModalSheet<void>(
      context: context,
      builder: (BuildContext ctx) {
        return StatefulBuilder(
          builder: (BuildContext sCtx, StateSetter setModalState) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        HomigoStrings.tr(lang, 'filters'),
                        style: Theme.of(sCtx).textTheme.titleLarge,
                      ),
                      TextButton(
                        onPressed: () {
                          setModalState(() {
                            tempSpecs.clear();
                            tempCity = null;
                            tempMinRating = 0;
                            tempAvail = _AvailFilter.any;
                            tempSort = _ProSort.rating;
                          });
                        },
                        child: Text(HomigoStrings.tr(lang, 'reset_filters')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    HomigoStrings.tr(lang, 'specialty'),
                    style: Theme.of(sCtx).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _allSpecialties.map((String s) {
                      final bool active = tempSpecs.contains(s);
                      return HomigoFilterChip(
                        label: s,
                        selected: active,
                        onTap: () => setModalState(() {
                          if (active) {
                            tempSpecs.remove(s);
                          } else {
                            tempSpecs.add(s);
                          }
                        }),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    HomigoStrings.tr(lang, 'city'),
                    style: Theme.of(sCtx).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'all_cities'),
                        selected: tempCity == null,
                        onTap: () => setModalState(() => tempCity = null),
                      ),
                      ...HomigoConstants.cities.map(
                        (String c) => HomigoFilterChip(
                          label: c,
                          selected: tempCity == c,
                          onTap: () => setModalState(() => tempCity = c),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    HomigoStrings.tr(lang, 'min_rating'),
                    style: Theme.of(sCtx).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'rating_any'),
                        selected: tempMinRating == 0,
                        onTap: () => setModalState(() => tempMinRating = 0),
                      ),
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'rating_3_plus'),
                        selected: tempMinRating == 3.0,
                        onTap: () => setModalState(() => tempMinRating = 3.0),
                      ),
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'rating_4_plus'),
                        selected: tempMinRating == 4.0,
                        onTap: () => setModalState(() => tempMinRating = 4.0),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    HomigoStrings.tr(lang, 'availability_filter'),
                    style: Theme.of(sCtx).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'rating_any'),
                        selected: tempAvail == _AvailFilter.any,
                        onTap: () =>
                            setModalState(() => tempAvail = _AvailFilter.any),
                      ),
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'available_today'),
                        selected: tempAvail == _AvailFilter.today,
                        onTap: () =>
                            setModalState(() => tempAvail = _AvailFilter.today),
                      ),
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'avail_this_week'),
                        selected: tempAvail == _AvailFilter.thisWeek,
                        onTap: () => setModalState(
                            () => tempAvail = _AvailFilter.thisWeek),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    HomigoStrings.tr(lang, 'sort_by'),
                    style: Theme.of(sCtx).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'sort_rating'),
                        selected: tempSort == _ProSort.rating,
                        onTap: () =>
                            setModalState(() => tempSort = _ProSort.rating),
                      ),
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'sort_experience'),
                        selected: tempSort == _ProSort.experience,
                        onTap: () => setModalState(
                            () => tempSort = _ProSort.experience),
                      ),
                      HomigoFilterChip(
                        label: HomigoStrings.tr(lang, 'sort_name'),
                        selected: tempSort == _ProSort.name,
                        onTap: () =>
                            setModalState(() => tempSort = _ProSort.name),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  HomigoPrimaryButton(
                    label: HomigoStrings.tr(lang, 'apply_filters'),
                    onPressed: () {
                      setState(() {
                        _selectedSpecialties
                          ..clear()
                          ..addAll(tempSpecs);
                        _selectedCity = tempCity;
                        _minRating = tempMinRating;
                        _availFilter = tempAvail;
                        _sort = tempSort;
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    _consumeNavigationPresets();

    final LanguageCode lang = ref.watch(languageProvider);
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AsyncValue<List<Professional>> prosAsync =
        ref.watch(approvedProfessionalsProvider);
    final Map<String, bool> presence =
        ref.watch(onlinePresenceProvider).valueOrNull ??
            const <String, bool>{};

    final DateTime nowKarachi = SlotUtils.karachiNow();
    final int activeFiltersCount = _selectedSpecialties.length +
        (_selectedCity != null ? 1 : 0) +
        (_minRating > 0 ? 1 : 0) +
        (_availFilter != _AvailFilter.any ? 1 : 0);

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'nav_professionals'),
        actions: <Widget>[
          IconButton(
            tooltip: HomigoStrings.tr(lang, 'filters'),
            onPressed: () => _openFilterSheet(lang),
            icon: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                const Icon(LucideIcons.slidersHorizontal,
                    size: 21, color: HomigoColors.ink),
                if (activeFiltersCount > 0)
                  PositionedDirectional(
                    end: -4,
                    top: -4,
                    child: Container(
                      width: 14,
                      height: 14,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(
                        color: HomigoColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '$activeFiltersCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (offline) HomigoOfflineBanner(lang: lang),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
            child: TextField(
              controller: _searchCtrl,
              focusNode: _searchFocus,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: HomigoStrings.tr(lang, 'home_search_hint'),
                prefixIcon: const Icon(
                  LucideIcons.search,
                  size: 20,
                  color: HomigoColors.slate,
                ),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                        icon: const Icon(LucideIcons.x, size: 18),
                      )
                    : null,
              ),
            ),
          ),
          // Quick City Chips
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: <Widget>[
                HomigoFilterChip(
                  label: HomigoStrings.tr(lang, 'all_cities'),
                  selected: _selectedCity == null,
                  onTap: () => setState(() => _selectedCity = null),
                ),
                const SizedBox(width: 8),
                ...HomigoConstants.cities.map((String c) {
                  return Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: HomigoFilterChip(
                      label: c,
                      selected: _selectedCity == c,
                      onTap: () => setState(() => _selectedCity = c),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: prosAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(20),
                child: HomigoListSkeleton(count: 4),
              ),
              error: (Object err, _) => HomigoErrorState(
                message: ErrorMapper.localize(err, lang),
                retryLabel: HomigoStrings.tr(lang, 'retry'),
                onRetry: () => ref.invalidate(approvedProfessionalsProvider),
              ),
              data: (List<Professional> pros) {
                final String q = _searchCtrl.text.trim().toLowerCase();
                final List<Professional> filtered = pros.where((Professional p) {
                  if (q.isNotEmpty) {
                    final bool matchesName =
                        p.fullName.toLowerCase().contains(q) ||
                            p.specialty.toLowerCase().contains(q);
                    if (!matchesName) return false;
                  }
                  if (_selectedCity != null && p.city != _selectedCity) {
                    return false;
                  }
                  if (_selectedSpecialties.isNotEmpty &&
                      !_selectedSpecialties.contains(p.specialty)) {
                    return false;
                  }
                  if (_minRating > 0 && p.avgRating < _minRating) {
                    return false;
                  }
                  if (_availFilter == _AvailFilter.today &&
                      !_isAvailableToday(p, nowKarachi)) {
                    return false;
                  }
                  if (_availFilter == _AvailFilter.thisWeek &&
                      !_isAvailableThisWeek(p, nowKarachi)) {
                    return false;
                  }
                  return true;
                }).toList();

                filtered.sort((Professional a, Professional b) {
                  switch (_sort) {
                    case _ProSort.rating:
                      final int cmp = b.avgRating.compareTo(a.avgRating);
                      return cmp != 0
                          ? cmp
                          : b.totalRatings.compareTo(a.totalRatings);
                    case _ProSort.experience:
                      return b.experienceYears.compareTo(a.experienceYears);
                    case _ProSort.name:
                      return a.fullName.compareTo(b.fullName);
                  }
                });

                if (filtered.isEmpty) {
                  return HomigoEmptyState(
                    icon: LucideIcons.stethoscope,
                    message:
                        '${HomigoStrings.tr(lang, 'no_pros')}\n${HomigoStrings.tr(lang, 'no_pros_sub')}',
                    actionLabel: HomigoStrings.tr(lang, 'reset_filters'),
                    onAction: _resetFilters,
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 110),
                  itemCount: filtered.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (BuildContext ctx, int i) {
                    final Professional p = filtered[i];
                    final bool availToday = _isAvailableToday(p, nowKarachi);
                    final bool isOnline = presence[p.id] == true;
                    return HomigoCard(
                      onTap: () => context.push('/pro/${p.id}'),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Stack(
                            clipBehavior: Clip.none,
                            children: <Widget>[
                              Hero(
                                tag: 'pro_avatar_${p.id}',
                                child: ClipOval(
                                  child: p.photoUrl.isNotEmpty
                                      ? Image.network(
                                          CloudinaryUrl.avatar256(p.photoUrl),
                                          width: 60,
                                          height: 60,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              _proPlaceholder(),
                                        )
                                      : _proPlaceholder(),
                                ),
                              ),
                              if (isOnline)
                                PositionedDirectional(
                                  end: 0,
                                  bottom: 0,
                                  child: Container(
                                    width: 13,
                                    height: 13,
                                    decoration: BoxDecoration(
                                      color: HomigoColors.success,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
                                        p.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(ctx)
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
                                  '${p.specialty} · ${p.experienceYears} ${HomigoStrings.tr(lang, 'years_short')} · ${p.city}',
                                  style: Theme.of(ctx)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: HomigoColors.slate),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: <Widget>[
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        const Icon(
                                          LucideIcons.star,
                                          size: 14,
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
                                      ],
                                    ),
                                    if (availToday)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: HomigoColors.successTint,
                                          borderRadius:
                                              BorderRadius.circular(99),
                                        ),
                                        child: Text(
                                          HomigoStrings.tr(
                                              lang, 'available_today'),
                                          style: Theme.of(ctx)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: HomigoColors.success,
                                                fontWeight: FontWeight.w600,
                                                fontSize: 11,
                                              ),
                                        ),
                                      ),
                                    Text(
                                      p.feePKR != null
                                          ? '${HomigoStrings.tr(lang, 'pkr')} ${p.feePKR}'
                                          : HomigoStrings.tr(
                                              lang, 'fee_on_visit'),
                                      style: Theme.of(ctx)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: HomigoColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _proPlaceholder() {
    return Container(
      width: 60,
      height: 60,
      color: HomigoColors.tealTint,
      alignment: Alignment.center,
      child: const Icon(
        LucideIcons.stethoscope,
        size: 26,
        color: HomigoColors.primary,
      ),
    );
  }
}
