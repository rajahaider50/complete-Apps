import 'dart:math';

import '../models/enums.dart';
import '../models/professional_model.dart';

/// Deterministic slot generation, Karachi UTC+5 time checks, booking IDs, and
/// rating math (§6.2 & §6.3).
abstract final class SlotUtils {
  static const Duration karachiOffset = Duration(hours: 5);

  /// Current wall-clock DateTime in Asia/Karachi (UTC+5).
  static DateTime karachiNow([DateTime? utcNow]) {
    final DateTime base = (utcNow ?? DateTime.now()).toUtc();
    return base.add(karachiOffset);
  }

  static String formatYmd(DateTime dt) {
    final String y = dt.year.toString().padLeft(4, '0');
    final String m = dt.month.toString().padLeft(2, '0');
    final String d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatHm(int totalMinutes) {
    final int h = (totalMinutes ~/ 60) % 24;
    final int m = totalMinutes % 60;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }

  static int? parseHmToMinutes(String hm) {
    final List<String> parts = hm.split(':');
    if (parts.length != 2) return null;
    final int? h = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  /// Deterministic Firestore slotLock document ID matching firestore.rules.
  static String slotLockId(
    String professionalId,
    String dateYmd,
    String slotHm,
  ) {
    return '${professionalId}_${dateYmd.replaceAll('-', '')}_${slotHm.replaceAll(':', '')}';
  }

  /// Next 14 Karachi dates starting today (index 0 .. 13).
  static List<DateTime> next14Days([DateTime? karachiToday]) {
    final DateTime base = karachiToday ?? karachiNow();
    final DateTime start = DateTime.utc(base.year, base.month, base.day);
    return List<DateTime>.generate(
      14,
      (int i) => start.add(Duration(days: i)),
    );
  }

  /// Generates all slots `[startTime, endTime)` stepping by `slotMinutes`.
  static List<String> generateDaySlots(AvailabilitySchedule schedule) {
    final int? startMin = parseHmToMinutes(schedule.startTime);
    final int? endMin = parseHmToMinutes(schedule.endTime);
    if (startMin == null || endMin == null || endMin <= startMin) {
      return const <String>[];
    }
    final int step = schedule.slotMinutes > 0 ? schedule.slotMinutes : 30;
    final List<String> out = <String>[];
    for (int t = startMin; t + step <= endMin; t += step) {
      out.add(formatHm(t));
    }
    return out;
  }

  /// True if `dateYmd` + `slotHm` is in the past or within 30 min buffer in Karachi.
  static bool isSlotInPastKarachi(
    String dateYmd,
    String slotHm, {
    DateTime? nowKarachi,
  }) {
    final DateTime now = nowKarachi ?? karachiNow();
    final String today = formatYmd(now);
    final int cmp = dateYmd.compareTo(today);
    if (cmp < 0) return true;
    if (cmp > 0) return false;
    final int? slotMin = parseHmToMinutes(slotHm);
    if (slotMin == null) return true;
    final int cutoffMin = now.hour * 60 + now.minute + 30;
    return slotMin <= cutoffMin;
  }

  /// Counts free slots for today for "Available Today" badge & previews.
  static List<String> availableSlotsForDate({
    required AvailabilitySchedule schedule,
    required String dateYmd,
    required int weekdayIso,
    Set<String> lockedSlotTimes = const <String>{},
    DateTime? nowKarachi,
  }) {
    if (!schedule.days.contains(weekdayIso)) return const <String>[];
    if (schedule.offDates.contains(dateYmd)) return const <String>[];
    return generateDaySlots(schedule).where((String slot) {
      if (lockedSlotTimes.contains(slot)) return false;
      if (isSlotInPastKarachi(dateYmd, slot, nowKarachi: nowKarachi)) {
        return false;
      }
      return true;
    }).toList();
  }

  /// Checks status transition guard (§6.2).
  static bool canTransitionAppointment({
    required AppointmentStatus current,
    required AppointmentStatus next,
    required UserRole actorRole,
    String? appointmentDateYmd,
    bool allowEarlyComplete = false,
    DateTime? nowKarachi,
  }) {
    if (actorRole == UserRole.admin) {
      return (current == AppointmentStatus.pending ||
              current == AppointmentStatus.confirmed) &&
          next == AppointmentStatus.cancelled;
    }
    if (actorRole == UserRole.professional) {
      if (current == AppointmentStatus.pending &&
          (next == AppointmentStatus.confirmed ||
              next == AppointmentStatus.declined)) {
        return true;
      }
      if ((current == AppointmentStatus.pending ||
              current == AppointmentStatus.confirmed) &&
          next == AppointmentStatus.cancelled) {
        return true;
      }
      if (current == AppointmentStatus.confirmed &&
          next == AppointmentStatus.completed) {
        if (allowEarlyComplete) return true;
        if (appointmentDateYmd == null) return false;
        final String today = formatYmd(nowKarachi ?? karachiNow());
        return appointmentDateYmd.compareTo(today) <= 0;
      }
      return false;
    }
    if (actorRole == UserRole.patient) {
      if ((current == AppointmentStatus.pending ||
              current == AppointmentStatus.confirmed) &&
          (next == AppointmentStatus.cancelled ||
              next == AppointmentStatus.pending)) {
        return true;
      }
      return false;
    }
    return false;
  }

  /// §6.3 rounded average rating formula: `(avg * n + stars) / (n + 1)` rounded to 1 decimal.
  static double nextAverageRating(double currentAvg, int currentCount, int stars) {
    final double raw = (currentAvg * currentCount + stars) / (currentCount + 1);
    return (raw * 10).round() / 10.0;
  }

  static String generateBookingId([DateTime? nowKarachi]) {
    const String chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final DateTime dt = nowKarachi ?? karachiNow();
    final String yy = (dt.year % 100).toString().padLeft(2, '0');
    final String mm = dt.month.toString().padLeft(2, '0');
    final String dd = dt.day.toString().padLeft(2, '0');
    final Random rng = Random.secure();
    final String suffix =
        List<String>.generate(4, (_) => chars[rng.nextInt(chars.length)])
            .join();
    return 'HC-$yy$mm$dd-$suffix';
  }
}
