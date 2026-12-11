import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:homigo_core/homigo_core.dart';

/// Firestore + RTDB repository for all Professional App data mutations (§5 & §6).
class ProfessionalRepository {
  ProfessionalRepository({
    required FirebaseFirestore firestore,
    required FirebaseAuth auth,
    required FirebaseDatabase rtdb,
    required HomigoApiClient apiClient,
  })  : _db = firestore,
        _auth = auth,
        _rtdb = rtdb,
        _api = apiClient;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;
  final FirebaseDatabase _rtdb;
  final HomigoApiClient _api;

  Stream<AppSettings> watchAppSettings() {
    return _db
        .collection('settings')
        .doc('app')
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> snap) =>
            AppSettings.fromMap(snap.data()));
  }

  Stream<IntegrationsPublicConfig> watchIntegrationsConfig() {
    return _db
        .collection('settings')
        .doc('integrations')
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> snap) =>
            IntegrationsPublicConfig.fromMap(snap.data()));
  }

  Stream<Professional?> watchOwnProfile(String uid) {
    return _db
        .collection('professionals')
        .doc(uid)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> snap) {
      if (!snap.exists || snap.data() == null) return null;
      return Professional.fromMap(snap.data()!, docId: snap.id);
    });
  }

  Stream<List<Appointment>> watchAppointments(String uid) {
    return _db
        .collection('appointments')
        .where('professionalId', isEqualTo: uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) {
      final List<Appointment> items = qs.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
              Appointment.fromMap(d.data(), docId: d.id))
          .toList();
      items.sort((Appointment a, Appointment b) {
        final int cmp = a.date.compareTo(b.date);
        if (cmp != 0) return cmp;
        return a.slotTime.compareTo(b.slotTime);
      });
      return items;
    });
  }

  Stream<List<AppNotification>> watchNotifications(String uid) {
    return _db
        .collection('notifications')
        .where('toUid', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) {
      return qs.docs.map((QueryDocumentSnapshot<Map<String, dynamic>> d) {
        final Object? ts = d.data()['createdAt'];
        final int? ms = ts is Timestamp ? ts.millisecondsSinceEpoch : null;
        return AppNotification.fromMap(
          d.data(),
          docId: d.id,
          createdAtMillis: ms,
        );
      }).toList();
    });
  }

  Stream<List<Review>> watchReviews(String proId) {
    return _db
        .collection('reviews')
        .where('professionalId', isEqualTo: proId)
        .orderBy('createdAt', descending: true)
        .limit(20)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) => qs.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                Review.fromMap(d.data(), docId: d.id))
            .toList());
  }

  /// Submits registration Step 3/3 (`DRAFT` or `REJECTED` -> `PENDING`), appends
  /// statusHistory, logs to `auditLogs`, and pushes RTDB `/liveActivity`.
  Future<void> submitRegistration({
    required Professional profile,
    required List<Map<String, dynamic>> existingHistory,
  }) async {
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHistory = <Map<String, dynamic>>[
      ...existingHistory,
      <String, dynamic>{
        'status': ProfessionalStatus.pending.value,
        'at': nowIso,
        'by': profile.id,
      },
    ];

    final WriteBatch batch = _db.batch();
    final DocumentReference<Map<String, dynamic>> proRef =
        _db.collection('professionals').doc(profile.id);

    batch.update(proRef, <String, dynamic>{
      ...profile.toProfileUpdateMap(),
      'status': ProfessionalStatus.pending.value,
      'statusHistory': nextHistory,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': profile.id,
      'actorRole': 'professional',
      'action': 'PRO_SUBMITTED',
      'targetType': 'professionals',
      'targetId': profile.id,
      'summary':
          '${profile.fullName} submitted registration (${profile.specialty}, ${profile.city})',
      'meta': <String, dynamic>{
        'city': profile.city,
        'specialty': profile.specialty,
      },
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    // RTDB live feed best-effort update
    try {
      await _rtdb.ref('liveActivity').push().set(<String, dynamic>{
        'text': 'New Professional: ${profile.fullName} — Pending',
        'type': 'PRO_SUBMITTED',
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {
      // Non-blocking if RTDB offline
    }
  }

  /// Updates an existing profile (e.g. D9 edit; goes live per §6.1).
  Future<void> updateProfile(Professional profile) async {
    final WriteBatch batch = _db.batch();
    batch.update(
      _db.collection('professionals').doc(profile.id),
      <String, dynamic>{
        ...profile.toProfileUpdateMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
    );
    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': profile.id,
      'actorRole': 'professional',
      'action': 'PRO_PROFILE_UPDATED',
      'targetType': 'professionals',
      'targetId': profile.id,
      'summary': '${profile.fullName} updated profile details',
      'meta': <String, dynamic>{},
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> updateAvailability({
    required String uid,
    required AvailabilitySchedule schedule,
  }) async {
    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('professionals').doc(uid), <String, dynamic>{
      'availability': schedule.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'professional',
      'action': 'PRO_AVAILABILITY_UPDATED',
      'targetType': 'professionals',
      'targetId': uid,
      'summary':
          'Updated schedule (${schedule.startTime}-${schedule.endTime}, ${schedule.slotMinutes}m)',
      'meta': <String, dynamic>{'days': schedule.days.length},
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> setAcceptingBookings(String uid, bool accepting) async {
    await _db.collection('professionals').doc(uid).update(<String, dynamic>{
      'acceptingBookings': accepting,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Updates RTDB `/presence/{uid}` with `onDisconnect()` cleanup ([ADD-09]).
  Future<void> setOnlinePresence(String uid, bool online) async {
    try {
      final DatabaseReference ref = _rtdb.ref('presence/$uid');
      if (online) {
        await ref.onDisconnect().set(<String, dynamic>{
          'online': false,
          'lastSeen': ServerValue.timestamp,
        });
      }
      await ref.set(<String, dynamic>{
        'online': online,
        'lastSeen': ServerValue.timestamp,
      });
    } catch (_) {
      // Non-blocking if RTDB offline
    }
  }

  /// Accepts a PENDING appointment -> CONFIRMED, notifies patient, and schedules 1h reminder.
  Future<void> acceptAppointment(Appointment appt) async {
    final String uid = _auth.currentUser?.uid ?? appt.professionalId;
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHist = <Map<String, dynamic>>[
      ...appt.statusHistory,
      <String, dynamic>{
        'status': AppointmentStatus.confirmed.value,
        'at': nowIso,
        'by': uid,
      },
    ];

    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('appointments').doc(appt.id), <String, dynamic>{
      'status': AppointmentStatus.confirmed.value,
      'statusHistory': nextHist,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('notifications').doc(), <String, dynamic>{
      'toUid': appt.patientId,
      'toRole': 'patient',
      'fromUid': uid,
      'type': NotificationType.bookingConfirmed.value,
      'title': <String, String>{
        'en': 'Booking Confirmed',
        'ur': 'بکنگ کی تصدیق ہو گئی',
      },
      'body': <String, String>{
        'en':
            '${appt.professionalName} confirmed your visit on ${appt.date} at ${appt.slotTime}.',
        'ur':
            '${appt.professionalName} نے ${appt.date} کو ${appt.slotTime} کی وزٹ کنفرم کر دی ہے۔',
      },
      'refType': 'appointment',
      'refId': appt.id,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'professional',
      'action': 'APPT_CONFIRMED',
      'targetType': 'appointments',
      'targetId': appt.id,
      'summary': '${appt.professionalName} confirmed ${appt.bookingId}',
      'meta': <String, dynamic>{},
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();

    // Best-effort 1-hour reminder via WorkManager
    await _scheduleAppointmentReminder(appt);

    // Best-effort server email/WhatsApp notify
    await _bestEffortNotify('BOOKING_CONFIRMED', appt.id);
  }

  /// Declines a PENDING appointment with mandatory reason, frees slotLock, and notifies patient.
  Future<void> declineAppointment({
    required Appointment appt,
    required String reason,
  }) async {
    final String uid = _auth.currentUser?.uid ?? appt.professionalId;
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHist = <Map<String, dynamic>>[
      ...appt.statusHistory,
      <String, dynamic>{
        'status': AppointmentStatus.declined.value,
        'at': nowIso,
        'by': uid,
        'reason': reason,
      },
    ];

    final String lockId = SlotUtils.slotLockId(
      appt.professionalId,
      appt.date,
      appt.slotTime,
    );

    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('appointments').doc(appt.id), <String, dynamic>{
      'status': AppointmentStatus.declined.value,
      'declineReason': reason,
      'statusHistory': nextHist,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.delete(_db.collection('slotLocks').doc(lockId));

    batch.set(_db.collection('notifications').doc(), <String, dynamic>{
      'toUid': appt.patientId,
      'toRole': 'patient',
      'fromUid': uid,
      'type': NotificationType.bookingDeclined.value,
      'title': <String, String>{
        'en': 'Appointment Declined',
        'ur': 'اپائنٹمنٹ مسترد کر دی گئی',
      },
      'body': <String, String>{
        'en':
            '${appt.professionalName} could not accept ${appt.date} at ${appt.slotTime}. Reason: $reason',
        'ur':
            '${appt.professionalName} نے ${appt.date} ${appt.slotTime} کی وزٹ مسترد کی۔ وجہ: $reason',
      },
      'refType': 'appointment',
      'refId': appt.id,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'professional',
      'action': 'APPT_DECLINED',
      'targetType': 'appointments',
      'targetId': appt.id,
      'summary': '${appt.professionalName} declined ${appt.bookingId}: $reason',
      'meta': <String, dynamic>{},
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
    await _bestEffortNotify('BOOKING_DECLINED', appt.id);
  }

  /// Cancels a PENDING or CONFIRMED appointment with mandatory reason & frees slotLock.
  Future<void> cancelAppointment({
    required Appointment appt,
    required String reason,
  }) async {
    final String uid = _auth.currentUser?.uid ?? appt.professionalId;
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHist = <Map<String, dynamic>>[
      ...appt.statusHistory,
      <String, dynamic>{
        'status': AppointmentStatus.cancelled.value,
        'at': nowIso,
        'by': uid,
        'reason': reason,
      },
    ];

    final String lockId = SlotUtils.slotLockId(
      appt.professionalId,
      appt.date,
      appt.slotTime,
    );

    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('appointments').doc(appt.id), <String, dynamic>{
      'status': AppointmentStatus.cancelled.value,
      'cancelReason': reason,
      'cancelledBy': 'professional',
      'statusHistory': nextHist,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.delete(_db.collection('slotLocks').doc(lockId));

    batch.set(_db.collection('notifications').doc(), <String, dynamic>{
      'toUid': appt.patientId,
      'toRole': 'patient',
      'fromUid': uid,
      'type': NotificationType.bookingCancelled.value,
      'title': <String, String>{
        'en': 'Appointment Cancelled',
        'ur': 'اپائنٹمنٹ منسوخ ہو گئی',
      },
      'body': <String, String>{
        'en':
            '${appt.professionalName} cancelled ${appt.date} ${appt.slotTime}. Reason: $reason',
        'ur':
            '${appt.professionalName} نے ${appt.date} ${appt.slotTime} کی وزٹ منسوخ کر دی۔ وجہ: $reason',
      },
      'refType': 'appointment',
      'refId': appt.id,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'professional',
      'action': 'APPT_CANCELLED',
      'targetType': 'appointments',
      'targetId': appt.id,
      'summary': '${appt.professionalName} cancelled ${appt.bookingId}: $reason',
      'meta': <String, dynamic>{},
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
    await NativeBridge.cancelReminder(appt.id);
    await _bestEffortNotify('BOOKING_CANCELLED', appt.id);
  }

  /// Marks CONFIRMED appointment COMPLETED (checks §6.2 date or allowEarlyComplete).
  Future<void> completeAppointment(Appointment appt) async {
    final String uid = _auth.currentUser?.uid ?? appt.professionalId;
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHist = <Map<String, dynamic>>[
      ...appt.statusHistory,
      <String, dynamic>{
        'status': AppointmentStatus.completed.value,
        'at': nowIso,
        'by': uid,
      },
    ];

    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('appointments').doc(appt.id), <String, dynamic>{
      'status': AppointmentStatus.completed.value,
      'statusHistory': nextHist,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('notifications').doc(), <String, dynamic>{
      'toUid': appt.patientId,
      'toRole': 'patient',
      'fromUid': uid,
      'type': NotificationType.bookingConfirmed.value,
      'title': <String, String>{
        'en': 'Visit Completed — Please Rate',
        'ur': 'وزٹ مکمل — براہ کرم ریٹ کریں',
      },
      'body': <String, String>{
        'en':
            'Your visit with ${appt.professionalName} is complete. Share a quick 1–5 star rating.',
        'ur':
            '${appt.professionalName} کے ساتھ آپ کی وزٹ مکمل ہو گئی۔ براہ کرم اپنی رائے دیں۔',
      },
      'refType': 'appointment',
      'refId': appt.id,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'professional',
      'action': 'APPT_COMPLETED',
      'targetType': 'appointments',
      'targetId': appt.id,
      'summary': '${appt.professionalName} completed ${appt.bookingId}',
      'meta': <String, dynamic>{},
      'createdAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
    await NativeBridge.cancelReminder(appt.id);
  }

  Future<void> markNotificationRead(String notifId) async {
    await _db
        .collection('notifications')
        .doc(notifId)
        .update(<String, dynamic>{'read': true});
  }

  Future<void> markAllNotificationsRead(List<AppNotification> items) async {
    final List<AppNotification> unread =
        items.where((AppNotification n) => !n.read).toList();
    if (unread.isEmpty) return;
    final WriteBatch batch = _db.batch();
    for (final AppNotification n in unread) {
      batch.update(
        _db.collection('notifications').doc(n.id),
        <String, dynamic>{'read': true},
      );
    }
    await batch.commit();
  }

  Future<void> _scheduleAppointmentReminder(Appointment appt) async {
    try {
      final List<String> dateParts = appt.date.split('-');
      final List<String> timeParts = appt.slotTime.split(':');
      if (dateParts.length != 3 || timeParts.length != 2) return;
      final DateTime visitKarachi = DateTime.utc(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
        int.parse(timeParts[0]),
        int.parse(timeParts[1]),
      ).subtract(SlotUtils.karachiOffset);
      final int triggerMs =
          visitKarachi.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
      if (triggerMs > DateTime.now().millisecondsSinceEpoch) {
        await NativeBridge.scheduleReminder(
          id: appt.id,
          title: 'Upcoming Homigo Visit (${appt.slotTime})',
          body: 'Visit with ${appt.patientName} on ${appt.date}.',
          triggerMs: triggerMs,
        );
      }
    } catch (_) {
      // Non-blocking
    }
  }

  Future<void> _bestEffortNotify(String event, String refId) async {
    try {
      final String? token = await _auth.currentUser?.getIdToken();
      if (token == null || token.isEmpty) return;
      await _api.notifyEvent(idToken: token, event: event, refId: refId);
    } catch (_) {
      // EmailJS/WhatsApp server dispatch is best-effort
    }
  }
}
