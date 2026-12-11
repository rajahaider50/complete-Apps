import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Professional Availability & Schedule Management Screen (D8).
/// Saves working days (1..7), HH:mm start/end times, slotMinutes (15/30/45/60),
/// and off-dates (yyyy-MM-dd) without silently altering existing appointments.
class AvailabilityScreen extends ConsumerStatefulWidget {
  const AvailabilityScreen({super.key});

  @override
  ConsumerState<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends ConsumerState<AvailabilityScreen> {
  AvailabilitySchedule? _draft;
  String? _seededProId;
  bool _saving = false;
  String? _errorText;

  void _ensureSeeded(Professional pro) {
    if (_seededProId == pro.id && _draft != null) return;
    _seededProId = pro.id;
    _draft = AvailabilitySchedule(
      days: List<int>.from(pro.availability.days),
      startTime: pro.availability.startTime,
      endTime: pro.availability.endTime,
      slotMinutes: pro.availability.slotMinutes,
      offDates: List<String>.from(pro.availability.offDates),
    );
  }

  String _weekdayLabel(LanguageCode lang, int weekday) {
    return switch (weekday) {
      1 => HomigoStrings.tr(lang, 'weekday_mon'),
      2 => HomigoStrings.tr(lang, 'weekday_tue'),
      3 => HomigoStrings.tr(lang, 'weekday_wed'),
      4 => HomigoStrings.tr(lang, 'weekday_thu'),
      5 => HomigoStrings.tr(lang, 'weekday_fri'),
      6 => HomigoStrings.tr(lang, 'weekday_sat'),
      _ => HomigoStrings.tr(lang, 'weekday_sun'),
    };
  }

  TimeOfDay _parseTime(String hm) {
    final int mins = SlotUtils.parseHmToMinutes(hm) ?? 600;
    return TimeOfDay(hour: mins ~/ 60, minute: mins % 60);
  }

  String _formatTimeOfDay(TimeOfDay tod) {
    final String h = tod.hour.toString().padLeft(2, '0');
    final String m = tod.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final AvailabilitySchedule current = _draft!;
    final TimeOfDay initial =
        _parseTime(isStart ? current.startTime : current.endTime);
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) return;
    final String hm = _formatTimeOfDay(picked);
    setState(() {
      _errorText = null;
      _draft = isStart
          ? current.copyWith(startTime: hm)
          : current.copyWith(endTime: hm);
    });
  }

  Future<void> _pickOffDate() async {
    final DateTime now = SlotUtils.karachiNow();
    final DateTime initial = DateTime(now.year, now.month, now.day);
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial,
      lastDate: initial.add(const Duration(days: 90)),
    );
    if (picked == null) return;
    final String ymd = SlotUtils.formatYmd(picked);
    final List<String> updated = List<String>.from(_draft!.offDates);
    if (!updated.contains(ymd)) {
      updated.add(ymd);
      updated.sort();
      setState(() {
        _draft = _draft!.copyWith(offDates: updated);
      });
    }
  }

  Future<void> _save(Professional pro, LanguageCode lang) async {
    final AvailabilitySchedule schedule = _draft!;
    if (schedule.days.isEmpty) {
      setState(() => _errorText = HomigoStrings.tr(lang, 'avail_error_days'));
      return;
    }
    final int? startMin = SlotUtils.parseHmToMinutes(schedule.startTime);
    final int? endMin = SlotUtils.parseHmToMinutes(schedule.endTime);
    if (startMin == null || endMin == null || endMin <= startMin) {
      setState(() => _errorText = HomigoStrings.tr(lang, 'avail_error_time'));
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    try {
      await ref.read(professionalRepositoryProvider).updateAvailability(
            uid: pro.id,
            schedule: schedule,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(HomigoStrings.tr(lang, 'avail_saved'))),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorText = ErrorMapper.localize(e, lang));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AsyncValue<Professional?> proAsync =
        ref.watch(currentProfessionalProvider);

    return Scaffold(
      appBar: HomigoAppBar(title: HomigoStrings.tr(lang, 'nav_availability')),
      body: Column(
        children: <Widget>[
          if (isOffline) HomigoOfflineBanner(lang: lang),
          Expanded(
            child: proAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(HomigoSpacing.screenGutter),
                child: HomigoListSkeleton(count: 3),
              ),
              error: (Object err, _) => HomigoErrorState(
                message: ErrorMapper.localize(err, lang),
                retryLabel: HomigoStrings.tr(lang, 'retry'),
                onRetry: () => ref.invalidate(currentProfessionalProvider),
              ),
              data: (Professional? pro) {
                if (pro == null) {
                  return HomigoEmptyState(
                    icon: LucideIcons.calendarX,
                    message: HomigoStrings.tr(lang, 'locked_nav_desc'),
                  );
                }

                _ensureSeeded(pro);
                final AvailabilitySchedule schedule = _draft!;
                final List<String> previewSlots =
                    SlotUtils.generateDaySlots(schedule);

                return ListView(
                  padding: const EdgeInsets.fromLTRB(
                    HomigoSpacing.screenGutter,
                    HomigoSpacing.screenGutter,
                    HomigoSpacing.screenGutter,
                    108,
                  ),
                  children: <Widget>[
                    // Future-bookings-only notice banner
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: HomigoColors.tealTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: HomigoColors.primary.withValues(alpha: 0.25),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.info,
                            size: 18,
                            color: HomigoColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              HomigoStrings.tr(lang, 'avail_future_banner'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: HomigoColors.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Working Days (1..7)
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            HomigoStrings.tr(lang, 'avail_days'),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: List<Widget>.generate(7, (int idx) {
                              final int dayNum = idx + 1;
                              final bool selected =
                                  schedule.days.contains(dayNum);
                              return HomigoFilterChip(
                                label: _weekdayLabel(lang, dayNum),
                                selected: selected,
                                onTap: () {
                                  final List<int> nextDays =
                                      List<int>.from(schedule.days);
                                  if (selected) {
                                    nextDays.remove(dayNum);
                                  } else {
                                    nextDays.add(dayNum);
                                    nextDays.sort();
                                  }
                                  setState(() {
                                    _errorText = null;
                                    _draft = schedule.copyWith(days: nextDays);
                                  });
                                },
                              );
                            }),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Start & End time + Slot Length
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: _TimeBox(
                                  label: HomigoStrings.tr(lang, 'avail_start'),
                                  value: schedule.startTime,
                                  onTap: () => _pickTime(isStart: true),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _TimeBox(
                                  label: HomigoStrings.tr(lang, 'avail_end'),
                                  value: schedule.endTime,
                                  onTap: () => _pickTime(isStart: false),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Text(
                            HomigoStrings.tr(lang, 'avail_slot_len'),
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: const <int>[15, 30, 45, 60]
                                .map((int mins) {
                              return HomigoFilterChip(
                                label:
                                    '$mins ${HomigoStrings.tr(lang, 'minutes_short')}',
                                selected: schedule.slotMinutes == mins,
                                onTap: () {
                                  setState(() {
                                    _errorText = null;
                                    _draft =
                                        schedule.copyWith(slotMinutes: mins);
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Holidays / Off Dates
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  HomigoStrings.tr(lang, 'avail_off_dates'),
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _pickOffDate,
                                icon: const Icon(LucideIcons.calendarPlus,
                                    size: 16),
                                label: Text(
                                    HomigoStrings.tr(lang, 'add_off_date')),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (schedule.offDates.isEmpty)
                            Text(
                              HomigoStrings.tr(lang, 'no_off_dates'),
                              style: Theme.of(context).textTheme.bodyMedium,
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: schedule.offDates.map((String ymd) {
                                return Chip(
                                  label: Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      ymd,
                                      style: HomigoTypography.tabular,
                                    ),
                                  ),
                                  deleteIcon:
                                      const Icon(LucideIcons.x, size: 15),
                                  onDeleted: () {
                                    final List<String> nextOff =
                                        List<String>.from(schedule.offDates)
                                          ..remove(ymd);
                                    setState(() {
                                      _draft =
                                          schedule.copyWith(offDates: nextOff);
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Live Slot Preview
                    HomigoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: <Widget>[
                              Text(
                                HomigoStrings.tr(lang, 'avail_preview'),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                '${previewSlots.length}',
                                style: HomigoTypography.tabular.copyWith(
                                  color: HomigoColors.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (previewSlots.isEmpty)
                            Text(
                              HomigoStrings.tr(lang, 'avail_error_time'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: HomigoColors.error),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: previewSlots.map((String slot) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: HomigoColors.tealTint,
                                    borderRadius: BorderRadius.circular(10),
                                    border:
                                        Border.all(color: HomigoColors.line),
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

                    if (_errorText != null) ...<Widget>[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: HomigoColors.errorTint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _errorText!,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(color: HomigoColors.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    HomigoPrimaryButton(
                      label: HomigoStrings.tr(lang, 'save'),
                      icon: LucideIcons.check,
                      loading: _saving,
                      onPressed: isOffline ? null : () => _save(pro, lang),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        constraints:
            const BoxConstraints(minHeight: HomigoSpacing.minTouchTarget),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: HomigoColors.bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: HomigoColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.clock,
                  size: 16,
                  color: HomigoColors.primary,
                ),
                const SizedBox(width: 8),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    value,
                    style: HomigoTypography.tabular.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: HomigoColors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
