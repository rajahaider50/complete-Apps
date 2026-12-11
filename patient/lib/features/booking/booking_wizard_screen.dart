import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/services/patient_repository.dart';
import '../emergency/emergency_sheet.dart';

final StreamProviderFamily<Professional?, String> _bookingProProvider =
    StreamProvider.family<Professional?, String>((Ref ref, String id) {
  return ref.watch(patientRepositoryProvider).watchProfessional(id);
});

final StreamProviderFamily<Map<String, Set<String>>, String>
    _bookingLocksProvider =
    StreamProvider.family<Map<String, Set<String>>, String>((Ref ref, String id) {
  return ref.watch(patientRepositoryProvider).watchSlotLocksByDate(id);
});

/// Pure helper used by BookingWizard & unit tests ([ADD-02]).
abstract final class BookingRules {
  static bool canProceedFromDetails({
    required ForWhom forWhom,
    required String familyName,
    required bool isEmergencyRedFlag,
  }) {
    if (isEmergencyRedFlag) return false;
    if (forWhom == ForWhom.family && familyName.trim().length < 2) {
      return false;
    }
    return true;
  }
}

/// 4-step Booking & Reschedule Wizard (P7, [ADD-02] Red-flag, [ADD-12] Calendar).
class BookingWizardScreen extends ConsumerStatefulWidget {
  const BookingWizardScreen({
    super.key,
    required this.professionalId,
    this.rescheduleAppointment,
  });

  final String professionalId;
  final Appointment? rescheduleAppointment;

  @override
  ConsumerState<BookingWizardScreen> createState() =>
      _BookingWizardScreenState();
}

class _BookingWizardScreenState extends ConsumerState<BookingWizardScreen> {
  final TextEditingController _familyNameCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();

  int _step = 0; // 0..3; 4 = success confirmation view
  String? _selectedDateYmd;
  String? _selectedSlotHm;
  ForWhom _forWhom = ForWhom.self;
  bool _redFlagEmergency = false;
  bool _submitting = false;
  String? _error;
  Appointment? _confirmedAppt;

  bool get _isReschedule => widget.rescheduleAppointment != null;

  @override
  void initState() {
    super.initState();
    final Appointment? existing = widget.rescheduleAppointment;
    if (existing != null) {
      _forWhom = existing.forWhom;
      if (existing.familyName != null) {
        _familyNameCtrl.text = existing.familyName!;
      }
      if (existing.notes != null) {
        _notesCtrl.text = existing.notes!;
      }
    }
  }

  @override
  void dispose() {
    _familyNameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _weekdayLabel(LanguageCode lang, int weekday) => switch (weekday) {
        1 => HomigoStrings.tr(lang, 'weekday_mon'),
        2 => HomigoStrings.tr(lang, 'weekday_tue'),
        3 => HomigoStrings.tr(lang, 'weekday_wed'),
        4 => HomigoStrings.tr(lang, 'weekday_thu'),
        5 => HomigoStrings.tr(lang, 'weekday_fri'),
        6 => HomigoStrings.tr(lang, 'weekday_sat'),
        _ => HomigoStrings.tr(lang, 'weekday_sun'),
      };

  Future<void> _confirmBooking({
    required Patient patient,
    required Professional pro,
  }) async {
    if (_submitting || _selectedDateYmd == null || _selectedSlotHm == null) {
      return;
    }
    final LanguageCode lang = ref.read(languageProvider);
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      if (_isReschedule) {
        final Appointment existing = widget.rescheduleAppointment!;
        await ref
            .read(patientRepositoryProvider)
            .rescheduleAppointmentTransaction(
              existing: existing,
              newDateYmd: _selectedDateYmd!,
              newSlotTime: _selectedSlotHm!,
              actorUid: patient.id,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              HomigoStrings.tr(lang, 'appointment_rescheduled_msg'),
            ),
          ),
        );
        context.pop();
        return;
      }

      final Appointment created =
          await ref.read(patientRepositoryProvider).bookAppointmentTransaction(
                patient: patient,
                professional: pro,
                dateYmd: _selectedDateYmd!,
                slotTime: _selectedSlotHm!,
                forWhom: _forWhom,
                familyName: _forWhom == ForWhom.family
                    ? _familyNameCtrl.text.trim()
                    : null,
                notes: _notesCtrl.text.trim(),
              );
      if (!mounted) return;
      setState(() {
        _confirmedAppt = created;
        _step = 4;
      });
    } on SlotTakenException {
      if (!mounted) return;
      setState(() {
        _selectedSlotHm = null;
        _step = 1;
        _error = HomigoStrings.tr(lang, 'slot_just_taken');
      });
    } on ProUnavailableException {
      if (!mounted) return;
      setState(() {
        _error = HomigoStrings.tr(lang, 'pro_unavailable_title');
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = ErrorMapper.localize(e, lang));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _addToCalendar(Appointment appt, Professional pro) async {
    final List<String> d = appt.date.split('-');
    final List<String> t = appt.slotTime.split(':');
    if (d.length != 3 || t.length != 2) return;
    final DateTime startLocal = DateTime(
      int.parse(d[0]),
      int.parse(d[1]),
      int.parse(d[2]),
      int.parse(t[0]),
      int.parse(t[1]),
    );
    final int slotLen = pro.availability.slotMinutes;
    final DateTime endLocal = startLocal.add(Duration(minutes: slotLen));
    await NativeBridge.addToCalendar(
      title: 'HOMIGO CARE: ${pro.fullName}',
      description:
          'Booking ${appt.bookingId} (${pro.specialty}). Prototype Pay on Visit.',
      startMs: startLocal.millisecondsSinceEpoch,
      endMs: endLocal.millisecondsSinceEpoch,
      location: pro.city,
    );
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Patient? patient = ref.watch(currentPatientProvider).valueOrNull;
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final List<FamilyMember> family =
        ref.watch(familyMembersProvider).valueOrNull ?? const <FamilyMember>[];
    final AsyncValue<Professional?> proAsync =
        ref.watch(_bookingProProvider(widget.professionalId));
    final Map<String, Set<String>> locksByDate =
        ref.watch(_bookingLocksProvider(widget.professionalId)).valueOrNull ??
            const <String, Set<String>>{};

    return proAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (Object err, _) => Scaffold(
        appBar: HomigoAppBar(
          title: HomigoStrings.tr(lang, 'book'),
          showBack: true,
        ),
        body: HomigoErrorState(
          message: ErrorMapper.localize(err, lang),
          retryLabel: HomigoStrings.tr(lang, 'retry'),
          onRetry: () =>
              ref.invalidate(_bookingProProvider(widget.professionalId)),
        ),
      ),
      data: (Professional? pro) {
        if (pro == null ||
            patient == null ||
            pro.status != ProfessionalStatus.approved ||
            !pro.acceptingBookings) {
          return Scaffold(
            backgroundColor: HomigoColors.bg,
            appBar: HomigoAppBar(
              title: HomigoStrings.tr(lang, 'book'),
              showBack: true,
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: HomigoEmptyState(
                  icon: LucideIcons.ban,
                  message: HomigoStrings.tr(lang, 'pro_unavailable_title'),
                ),
              ),
            ),
          );
        }

        if (_step == 4 && _confirmedAppt != null) {
          final Appointment appt = _confirmedAppt!;
          return Scaffold(
            backgroundColor: HomigoColors.bg,
            body: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const HomigoSuccessCheckmark(size: 84),
                      const SizedBox(height: 18),
                      Text(
                        HomigoStrings.tr(lang, 'booking_confirmed_title'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 12),
                      HomigoCard(
                        child: Column(
                          children: <Widget>[
                            Text(
                              HomigoStrings.tr(lang, 'booking_id_label'),
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: HomigoColors.slate),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              appt.bookingId,
                              style: HomigoTypography.tabular.copyWith(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: HomigoColors.primary,
                              ),
                            ),
                            const Divider(height: 20),
                            Text(
                              '${pro.fullName} · ${pro.specialty}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${appt.date} · ${appt.slotTime}',
                              style: HomigoTypography.tabular.copyWith(
                                fontSize: 15,
                                color: HomigoColors.slate,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      HomigoSecondaryButton(
                        label: HomigoStrings.tr(lang, 'add_to_calendar'),
                        icon: LucideIcons.calendarPlus,
                        onPressed: () => _addToCalendar(appt, pro),
                      ),
                      const SizedBox(height: 12),
                      HomigoPrimaryButton(
                        label: HomigoStrings.tr(lang, 'view_appointment'),
                        onPressed: () =>
                            context.go('/appointment/${appt.id}'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        final DateTime nowKarachi = SlotUtils.karachiNow();
        final List<DateTime> days14 = SlotUtils.next14Days(nowKarachi);
        final String? activeDate = _selectedDateYmd;
        final List<String> openSlots = activeDate == null
            ? const <String>[]
            : SlotUtils.availableSlotsForDate(
                schedule: pro.availability,
                dateYmd: activeDate,
                weekdayIso: DateTime.parse(activeDate).weekday,
                lockedSlotTimes: locksByDate[activeDate] ?? const <String>{},
                nowKarachi: nowKarachi,
              );

        final List<String> allGeneratedForSelected = activeDate == null
            ? const <String>[]
            : SlotUtils.generateDaySlots(pro.availability);

        final String stepTitle = switch (_step) {
          0 => HomigoStrings.tr(lang, 'book_step_1'),
          1 => HomigoStrings.tr(lang, 'book_step_2'),
          2 => HomigoStrings.tr(lang, 'book_step_3'),
          _ => HomigoStrings.tr(lang, 'book_step_4'),
        };

        return Scaffold(
          backgroundColor: HomigoColors.bg,
          appBar: HomigoAppBar(
            title: _isReschedule
                ? HomigoStrings.tr(lang, 'reschedule_select_slot')
                : HomigoStrings.tr(lang, 'book'),
            showBack: true,
          ),
          body: SafeArea(
            child: Column(
              children: <Widget>[
                if (offline) HomigoOfflineBanner(lang: lang),
                // Progress strip
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        stepTitle,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: HomigoColors.primary,
                            ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: (_step + 1) / 4,
                          minHeight: 6,
                          backgroundColor: HomigoColors.line,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            HomigoColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: HomigoCard(
                      color: HomigoColors.errorTint,
                      borderColor: HomigoColors.error.withValues(alpha: 0.4),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            LucideIcons.circleAlert,
                            size: 18,
                            color: HomigoColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: HomigoColors.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: switch (_step) {
                      0 => _buildStepDate(days14, pro, lang),
                      1 => _buildStepSlots(
                          activeDate: activeDate,
                          allSlots: allGeneratedForSelected,
                          openSlots: openSlots,
                          locks: locksByDate[activeDate] ?? const <String>{},
                          nowKarachi: nowKarachi,
                          lang: lang,
                        ),
                      2 => _buildStepDetails(
                          lang: lang,
                          family: family,
                          settings: settings,
                          patient: patient,
                        ),
                      _ => _buildStepReview(pro, patient, lang),
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: Row(
                    children: <Widget>[
                      if (_step > 0) ...<Widget>[
                        Expanded(
                          child: HomigoSecondaryButton(
                            label: HomigoStrings.tr(lang, 'back'),
                            onPressed: _submitting
                                ? null
                                : () => setState(() {
                                      _error = null;
                                      _step--;
                                    }),
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        flex: 2,
                        child: HomigoPrimaryButton(
                          label: _step == 3
                              ? HomigoStrings.tr(lang, 'confirm_booking_cta')
                              : HomigoStrings.tr(lang, 'next'),
                          loading: _submitting,
                          onPressed: offline
                              ? null
                              : () {
                                  if (_step == 0) {
                                    if (_selectedDateYmd == null) return;
                                    setState(() {
                                      _selectedSlotHm = null;
                                      _error = null;
                                      _step = 1;
                                    });
                                  } else if (_step == 1) {
                                    if (_selectedSlotHm == null) return;
                                    setState(() {
                                      _error = null;
                                      _step = _isReschedule ? 3 : 2;
                                    });
                                  } else if (_step == 2) {
                                    if (!BookingRules.canProceedFromDetails(
                                      forWhom: _forWhom,
                                      familyName: _familyNameCtrl.text,
                                      isEmergencyRedFlag: _redFlagEmergency,
                                    )) {
                                      setState(() {
                                        _error = _redFlagEmergency
                                            ? HomigoStrings.tr(
                                                lang, 'red_flag_blocked')
                                            : '${HomigoStrings.tr(lang, 'other_family_name')} required';
                                      });
                                      return;
                                    }
                                    setState(() {
                                      _error = null;
                                      _step = 3;
                                    });
                                  } else {
                                    _confirmBooking(patient: patient, pro: pro);
                                  }
                                },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepDate(
      List<DateTime> days14, Professional pro, LanguageCode lang) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        HomigoCard(
          child: Row(
            children: <Widget>[
              const Icon(LucideIcons.calendar,
                  size: 20, color: HomigoColors.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${pro.fullName} · ${pro.specialty}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 102,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days14.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (BuildContext ctx, int i) {
              final DateTime dt = days14[i];
              final String ymd = SlotUtils.formatYmd(dt);
              final bool worksDay = pro.availability.days.contains(dt.weekday);
              final bool isOff = pro.availability.offDates.contains(ymd);
              final bool enabled = worksDay && !isOff;
              final bool selected = _selectedDateYmd == ymd;

              return GestureDetector(
                onTap: enabled
                    ? () => setState(() {
                          _selectedDateYmd = ymd;
                          _error = null;
                        })
                    : null,
                child: AnimatedContainer(
                  duration: HomigoMotion.fast,
                  width: 78,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: selected
                        ? HomigoColors.primary
                        : enabled
                            ? HomigoColors.surface
                            : HomigoColors.line.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: selected ? HomigoColors.primary : HomigoColors.line,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Text(
                        _weekdayLabel(lang, dt.weekday),
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.85)
                                  : enabled
                                      ? HomigoColors.slate
                                      : HomigoColors.slate.withValues(alpha: 0.5),
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${dt.day}',
                        style: HomigoTypography.tabular.copyWith(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? Colors.white
                              : enabled
                                  ? HomigoColors.ink
                                  : HomigoColors.slate.withValues(alpha: 0.5),
                        ),
                      ),
                      Text(
                        '${dt.month}/${dt.year % 100}',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              color: selected
                                  ? Colors.white.withValues(alpha: 0.8)
                                  : HomigoColors.slate,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStepSlots({
    required String? activeDate,
    required List<String> allSlots,
    required List<String> openSlots,
    required Set<String> locks,
    required DateTime nowKarachi,
    required LanguageCode lang,
  }) {
    if (activeDate == null || openSlots.isEmpty) {
      return HomigoEmptyState(
        icon: LucideIcons.clock,
        message: HomigoStrings.tr(lang, 'no_slots_date'),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 2.1,
      ),
      itemCount: allSlots.length,
      itemBuilder: (BuildContext ctx, int i) {
        final String slot = allSlots[i];
        final bool locked = locks.contains(slot);
        final bool past = SlotUtils.isSlotInPastKarachi(
          activeDate,
          slot,
          nowKarachi: nowKarachi,
        );
        final bool disabled = locked || past;
        final bool selected = _selectedSlotHm == slot;

        return Material(
          color: selected
              ? HomigoColors.primary
              : disabled
                  ? HomigoColors.line.withValues(alpha: 0.55)
                  : HomigoColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: disabled
                ? null
                : () => setState(() {
                      _selectedSlotHm = slot;
                      _error = null;
                    }),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? HomigoColors.primary : HomigoColors.line,
                ),
              ),
              child: Text(
                slot,
                style: HomigoTypography.tabular.copyWith(
                  fontWeight: FontWeight.w700,
                  decoration: disabled ? TextDecoration.lineThrough : null,
                  color: selected
                      ? Colors.white
                      : disabled
                          ? HomigoColors.slate.withValues(alpha: 0.55)
                          : HomigoColors.ink,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepDetails({
    required LanguageCode lang,
    required List<FamilyMember> family,
    required AppSettings settings,
    required Patient patient,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        HomigoCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                HomigoStrings.tr(lang, 'for_whom'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  HomigoFilterChip(
                    label: HomigoStrings.tr(lang, 'myself'),
                    selected: _forWhom == ForWhom.self,
                    onTap: () => setState(() => _forWhom = ForWhom.self),
                  ),
                  HomigoFilterChip(
                    label: HomigoStrings.tr(lang, 'family_member'),
                    selected: _forWhom == ForWhom.family,
                    onTap: () => setState(() => _forWhom = ForWhom.family),
                  ),
                ],
              ),
              if (_forWhom == ForWhom.family) ...<Widget>[
                const SizedBox(height: 12),
                if (family.isNotEmpty) ...<Widget>[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: family.map((FamilyMember fm) {
                      return ActionChip(
                        label: Text('${fm.name} (${fm.relation})'),
                        onPressed: () {
                          _familyNameCtrl.text = fm.name;
                          setState(() {});
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                ],
                HomigoTextField(
                  label: '${HomigoStrings.tr(lang, 'other_family_name')} *',
                  controller: _familyNameCtrl,
                ),
              ],
              const SizedBox(height: 14),
              HomigoTextField(
                label: HomigoStrings.tr(lang, 'patient_notes'),
                controller: _notesCtrl,
                hint: HomigoStrings.tr(lang, 'visit_notes_hint'),
                maxLines: 3,
                maxLength: 300,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // [ADD-02] Red-flag emergency safety check
        HomigoCard(
          color:
              _redFlagEmergency ? HomigoColors.errorTint : HomigoColors.surface,
          borderColor:
              _redFlagEmergency ? HomigoColors.error : HomigoColors.line,
          onTap: () {
            final bool next = !_redFlagEmergency;
            setState(() {
              _redFlagEmergency = next;
              _error = null;
            });
            if (next) {
              showEmergencySheet(
                context,
                lang: lang,
                emergencyNumber: settings.emergencyNumber,
                emergencyContact: patient.emergencyContact,
              );
            }
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Checkbox(
                    value: _redFlagEmergency,
                    activeColor: HomigoColors.error,
                    onChanged: (bool? v) {
                      final bool next = v == true;
                      setState(() {
                        _redFlagEmergency = next;
                        _error = null;
                      });
                      if (next) {
                        showEmergencySheet(
                          context,
                          lang: lang,
                          emergencyNumber: settings.emergencyNumber,
                          emergencyContact: patient.emergencyContact,
                        );
                      }
                    },
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        HomigoStrings.tr(lang, 'red_flag_label'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: _redFlagEmergency
                                  ? HomigoColors.error
                                  : HomigoColors.ink,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_redFlagEmergency) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  HomigoStrings.tr(lang, 'red_flag_blocked'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: HomigoColors.error,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                HomigoDestructiveButton(
                  label: HomigoStrings.tr(lang, 'call_1122_cta'),
                  icon: LucideIcons.phoneCall,
                  fullWidth: true,
                  onPressed: () => showEmergencySheet(
                    context,
                    lang: lang,
                    emergencyNumber: settings.emergencyNumber,
                    emergencyContact: patient.emergencyContact,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStepReview(
      Professional pro, Patient patient, LanguageCode lang) {
    final String who = _forWhom == ForWhom.family
        ? '${_familyNameCtrl.text.trim()} (${HomigoStrings.tr(lang, 'family_member')})'
        : '${patient.fullName} (${HomigoStrings.tr(lang, 'myself')})';
    return HomigoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            HomigoStrings.tr(lang, 'review_summary'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Divider(height: 20),
          _ReviewRow(
            label: HomigoStrings.tr(lang, 'nav_professionals'),
            value: '${pro.fullName} (${pro.specialty})',
          ),
          _ReviewRow(
            label: HomigoStrings.tr(lang, 'city'),
            value: pro.city,
          ),
          _ReviewRow(
            label: HomigoStrings.tr(lang, 'avail_days'),
            value: '${_selectedDateYmd ?? ''} · ${_selectedSlotHm ?? ''}',
          ),
          _ReviewRow(
            label: HomigoStrings.tr(lang, 'for_whom'),
            value: who,
          ),
          _ReviewRow(
            label: HomigoStrings.tr(lang, 'fee_pkr'),
            value: pro.feePKR != null
                ? '${HomigoStrings.tr(lang, 'pkr')} ${pro.feePKR}'
                : HomigoStrings.tr(lang, 'fee_on_visit'),
          ),
          const SizedBox(height: 10),
          HomigoDisclaimerBanner(
            text: HomigoStrings.tr(lang, 'pay_on_visit_note'),
          ),
        ],
      ),
    );
  }
}

class _ReviewRow extends StatelessWidget {
  const _ReviewRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: HomigoColors.slate),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
    );
  }
}
