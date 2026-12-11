import 'package:flutter_test/flutter_test.dart';
import 'package:homigo_core/homigo_core.dart';

void main() {
  group('PhoneUtils', () {
    test('normalises valid Pakistani formats to E.164', () {
      expect(PhoneUtils.normalizePkPhone('0301-7654321'), '+923017654321');
      expect(PhoneUtils.normalizePkPhone('03017654321'), '+923017654321');
      expect(PhoneUtils.normalizePkPhone('+923017654321'), '+923017654321');
      expect(PhoneUtils.normalizePkPhone('923017654321'), '+923017654321');
    });

    test('rejects invalid numbers and masks CNIC', () {
      expect(PhoneUtils.normalizePkPhone('12345'), isNull);
      expect(PhoneUtils.normalizePkPhone('0211234567'), isNull);
      expect(PhoneUtils.maskCnic('35202-1234567-9'), '*****-*******-9');
    });
  });

  group('SlotUtils', () {
    test('generates deterministic 30-min slots & slotLockId', () {
      const AvailabilitySchedule sched = AvailabilitySchedule(
        days: <int>[1, 2, 3, 4, 5, 6],
        startTime: '10:00',
        endTime: '12:00',
        slotMinutes: 30,
      );
      expect(
        SlotUtils.generateDaySlots(sched),
        <String>['10:00', '10:30', '11:00', '11:30'],
      );
      expect(
        SlotUtils.slotLockId('pro_1', '2026-12-12', '10:30'),
        'pro_1_20261212_1030',
      );
    });

    test('disables past slots + 30 min buffer on today in Karachi', () {
      final DateTime nowKarachi = DateTime.utc(2026, 12, 12, 10, 15);
      expect(
        SlotUtils.isSlotInPastKarachi('2026-12-12', '10:30',
            nowKarachi: nowKarachi),
        isTrue,
      );
      expect(
        SlotUtils.isSlotInPastKarachi('2026-12-12', '11:00',
            nowKarachi: nowKarachi),
        isFalse,
      );
      expect(
        SlotUtils.isSlotInPastKarachi('2026-12-11', '18:00',
            nowKarachi: nowKarachi),
        isTrue,
      );
    });

    test('enforces appointment status transition guards (§6.2)', () {
      expect(
        SlotUtils.canTransitionAppointment(
          current: AppointmentStatus.pending,
          next: AppointmentStatus.confirmed,
          actorRole: UserRole.professional,
        ),
        isTrue,
      );
      expect(
        SlotUtils.canTransitionAppointment(
          current: AppointmentStatus.confirmed,
          next: AppointmentStatus.completed,
          actorRole: UserRole.professional,
          appointmentDateYmd: '2026-12-25',
          allowEarlyComplete: false,
          nowKarachi: DateTime.utc(2026, 12, 12, 10, 0),
        ),
        isFalse,
      );
      expect(
        SlotUtils.canTransitionAppointment(
          current: AppointmentStatus.confirmed,
          next: AppointmentStatus.completed,
          actorRole: UserRole.professional,
          appointmentDateYmd: '2026-12-25',
          allowEarlyComplete: true,
          nowKarachi: DateTime.utc(2026, 12, 12, 10, 0),
        ),
        isTrue,
      );
      expect(SlotUtils.nextAverageRating(4.8, 5, 5), 4.8);
      expect(SlotUtils.nextAverageRating(4.0, 1, 5), 4.5);
    });
  });

  group('i18n & Models', () {
    test('every EN key has a non-empty UR translation', () {
      final List<String> enKeys = HomigoStrings.enKeys;
      final List<String> urKeys = HomigoStrings.urKeys;
      expect(urKeys.toSet().containsAll(enKeys), isTrue);
      for (final String k in enKeys) {
        expect(HomigoStrings.tr(LanguageCode.ur, k).trim(), isNotEmpty);
      }
    });

    test('Professional.fromMap round-trips §5 contract cleanly', () {
      final Professional pro = Professional.fromMap(<String, dynamic>{
        'id': 'pro_923017654321',
        'fullName': 'Dr. Ayesha Khan',
        'phone': '+923017654321',
        'gender': 'FEMALE',
        'city': 'Lahore',
        'age': 34,
        'photoUrl': 'https://res.cloudinary.com/demo/image/upload/v1/pro.jpg',
        'photoPublicId': 'homigo/demo/pro_01',
        'professionType': 'DOCTOR',
        'specialty': 'General Physician',
        'experienceYears': 8,
        'workMode': 'HOME',
        'feePKR': 2000,
        'status': 'APPROVED',
        'avgRating': 4.8,
        'totalRatings': 12,
        'isDemo': true,
      });
      expect(pro.status, ProfessionalStatus.approved);
      expect(pro.feePKR, 2000);
      expect(pro.toProfileUpdateMap()['searchName'], 'dr. ayesha khan');
    });
  });
}
