import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart' hide Transaction;
import 'package:homigo_core/homigo_core.dart';

class SlotTakenException implements Exception {
  const SlotTakenException();
}

class ProUnavailableException implements Exception {
  const ProUnavailableException();
}

/// Firestore + RTDB repository for all Patient App flows (§5 & §6).
class PatientRepository {
  PatientRepository({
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

  Stream<Patient?> watchOwnProfile(String uid) {
    return _db
        .collection('patients')
        .doc(uid)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> snap) {
      if (!snap.exists || snap.data() == null) return null;
      return Patient.fromMap(snap.data()!, docId: snap.id);
    });
  }

  Stream<List<FamilyMember>> watchFamilyMembers(String uid) {
    return _db
        .collection('patients')
        .doc(uid)
        .collection('familyMembers')
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) {
      final List<FamilyMember> list = qs.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
              FamilyMember.fromMap(d.data(), docId: d.id))
          .toList();
      list.sort((FamilyMember a, FamilyMember b) => a.name.compareTo(b.name));
      return list;
    });
  }

  Stream<List<Professional>> watchApprovedProfessionals() {
    return _db
        .collection('professionals')
        .where('status', isEqualTo: ProfessionalStatus.approved.value)
        .limit(100)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) => qs.docs
            .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
                Professional.fromMap(d.data(), docId: d.id))
            .toList());
  }

  Stream<Professional?> watchProfessional(String proId) {
    return _db
        .collection('professionals')
        .doc(proId)
        .snapshots()
        .map((DocumentSnapshot<Map<String, dynamic>> snap) {
      if (!snap.exists || snap.data() == null) return null;
      return Professional.fromMap(snap.data()!, docId: snap.id);
    });
  }

  Stream<Map<String, Set<String>>> watchSlotLocksByDate(String proId) {
    return _db
        .collection('slotLocks')
        .where('professionalId', isEqualTo: proId)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) {
      final Map<String, Set<String>> map = <String, Set<String>>{};
      for (final QueryDocumentSnapshot<Map<String, dynamic>> d in qs.docs) {
        final String date = (d.data()['date'] as String?) ?? '';
        final String slot = (d.data()['slotTime'] as String?) ?? '';
        if (date.isNotEmpty && slot.isNotEmpty) {
          map.putIfAbsent(date, () => <String>{}).add(slot);
        }
      }
      return map;
    });
  }

  Stream<List<Appointment>> watchAppointments(String uid) {
    return _db
        .collection('appointments')
        .where('patientId', isEqualTo: uid)
        .snapshots()
        .map((QuerySnapshot<Map<String, dynamic>> qs) {
      final List<Appointment> items = qs.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> d) =>
              Appointment.fromMap(d.data(), docId: d.id))
          .toList();
      items.sort((Appointment a, Appointment b) {
        final int cmp = b.date.compareTo(a.date);
        if (cmp != 0) return cmp;
        return b.slotTime.compareTo(a.slotTime);
      });
      return items;
    });
  }

  Stream<List<Review>> watchReviewsForPro(String proId) {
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

  Stream<Map<String, bool>> watchOnlinePresence() {
    return _rtdb.ref('presence').onValue.map((DatabaseEvent event) {
      final Object? val = event.snapshot.value;
      if (val is! Map<Object?, Object?>) return const <String, bool>{};
      final Map<String, bool> out = <String, bool>{};
      val.forEach((Object? key, Object? value) {
        if (key is String && value is Map<Object?, Object?>) {
          out[key] = value['online'] == true;
        }
      });
      return out;
    }).handleError((Object _) => const <String, bool>{});
  }

  Future<void> saveConsents(String uid, PatientConsents consents) {
    return _db.collection('patients').doc(uid).update(<String, dynamic>{
      'consents': consents.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> saveProfile(Patient patient) {
    return _db.collection('patients').doc(patient.id).update(<String, dynamic>{
      ...patient.toProfileMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateLanguage(String uid, LanguageCode lang) {
    return _db.collection('patients').doc(uid).update(<String, dynamic>{
      'languagePref': lang.code,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addFamilyMember(
    String uid, {
    required String name,
    required String relation,
    required int age,
  }) async {
    final DocumentReference<Map<String, dynamic>> ref =
        _db.collection('patients').doc(uid).collection('familyMembers').doc();
    await ref.set(<String, dynamic>{
      'id': ref.id,
      'name': name.trim(),
      'relation': relation.trim(),
      'age': age,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteFamilyMember(String uid, String memberId) {
    return _db
        .collection('patients')
        .doc(uid)
        .collection('familyMembers')
        .doc(memberId)
        .delete();
  }

  Future<void> softDeleteAccount(String uid) async {
    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('patients').doc(uid), <String, dynamic>{
      'status': PatientStatus.deleted.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'patient',
      'action': 'PATIENT_DELETED_SELF',
      'targetType': 'patients',
      'targetId': uid,
      'summary': 'Patient marked account deleted from Profile settings',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    await _auth.signOut();
  }

  /// Atomic slotLock + Appointment creation transaction (§6.2 & §6.3).
  Future<Appointment> bookAppointmentTransaction({
    required Patient patient,
    required Professional professional,
    required String dateYmd,
    required String slotTime,
    required ForWhom forWhom,
    String? familyName,
    String? notes,
  }) async {
    final String lockId =
        SlotUtils.slotLockId(professional.id, dateYmd, slotTime);
    final DocumentReference<Map<String, dynamic>> lockRef =
        _db.collection('slotLocks').doc(lockId);
    final DocumentReference<Map<String, dynamic>> proRef =
        _db.collection('professionals').doc(professional.id);
    final DocumentReference<Map<String, dynamic>> apptRef =
        _db.collection('appointments').doc();

    final String bookingId = SlotUtils.generateBookingId();
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final String effectivePatientName = forWhom == ForWhom.family &&
            familyName != null &&
            familyName.trim().isNotEmpty
        ? familyName.trim()
        : patient.fullName;

    await _db.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> lockSnap =
          await tx.get(lockRef);
      if (lockSnap.exists) {
        throw const SlotTakenException();
      }
      final DocumentSnapshot<Map<String, dynamic>> proSnap =
          await tx.get(proRef);
      final Map<String, dynamic>? proData = proSnap.data();
      if (!proSnap.exists ||
          proData == null ||
          proData['status'] != ProfessionalStatus.approved.value ||
          proData['acceptingBookings'] == false) {
        throw const ProUnavailableException();
      }

      tx.set(apptRef, <String, dynamic>{
        'id': apptRef.id,
        'bookingId': bookingId,
        'patientId': patient.id,
        'patientName': effectivePatientName,
        'patientAge': patient.age,
        'patientGender': patient.gender.value,
        if (patient.medicalNotes != null &&
            patient.medicalNotes!.trim().isNotEmpty)
          'medicalNotes': patient.medicalNotes!.trim(),
        'professionalId': professional.id,
        'professionalName': professional.fullName,
        'specialty': professional.specialty,
        'forWhom': forWhom.value,
        if (forWhom == ForWhom.family &&
            familyName != null &&
            familyName.trim().isNotEmpty)
          'familyName': familyName.trim(),
        'date': dateYmd,
        'slotTime': slotTime,
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        'status': AppointmentStatus.pending.value,
        if (professional.feePKR != null) 'feePKR': professional.feePKR,
        'proUnavailable': false,
        'statusHistory': <Map<String, dynamic>>[
          <String, dynamic>{
            'status': AppointmentStatus.pending.value,
            'at': nowIso,
            'by': patient.id,
          },
        ],
        'isDemo': patient.isDemo || professional.isDemo,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      tx.set(lockRef, <String, dynamic>{
        'professionalId': professional.id,
        'date': dateYmd,
        'slotTime': slotTime,
        'appointmentId': apptRef.id,
        'patientId': patient.id,
        'createdAt': FieldValue.serverTimestamp(),
      });
    });

    // Post-transaction notifications & audit log (non-blocking)
    try {
      final WriteBatch post = _db.batch();
      post.set(_db.collection('notifications').doc(), <String, dynamic>{
        'toUid': professional.id,
        'toRole': UserRole.professional.value,
        'fromUid': patient.id,
        'type': NotificationType.newRequest.value,
        'title': const LocalizedText(
          en: 'New Appointment Request',
          ur: 'نئی اپائنٹمنٹ کی درخواست',
        ).toMap(),
        'body': LocalizedText(
          en: '$effectivePatientName requested $dateYmd at $slotTime ($bookingId).',
          ur: '$effectivePatientName نے $dateYmd کو $slotTime کے لیے درخواست دی ہے ($bookingId)۔',
        ).toMap(),
        'refType': 'appointment',
        'refId': apptRef.id,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      post.set(_db.collection('auditLogs').doc(), <String, dynamic>{
        'actorUid': patient.id,
        'actorRole': 'patient',
        'action': 'BOOKING_CREATED',
        'targetType': 'appointments',
        'targetId': apptRef.id,
        'summary':
            '$effectivePatientName booked ${professional.fullName} on $dateYmd $slotTime',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await post.commit();
    } catch (_) {}

    await _scheduleReminderForSlot(
      appointmentId: apptRef.id,
      proName: professional.fullName,
      dateYmd: dateYmd,
      slotTime: slotTime,
    );

    try {
      await _rtdb.ref('liveActivity').push().set(<String, dynamic>{
        'text': 'New Booking: $bookingId ($dateYmd $slotTime)',
        'type': 'BOOKING_CREATED',
        'at': DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {}

    try {
      final String? token = await _auth.currentUser?.getIdToken();
      if (token != null) {
        await _api.notifyEvent(
          idToken: token,
          type: NotificationType.newRequest.value,
          appointmentId: apptRef.id,
          toUid: professional.id,
        );
      }
    } catch (_) {}

    return Appointment(
      id: apptRef.id,
      bookingId: bookingId,
      patientId: patient.id,
      patientName: effectivePatientName,
      patientAge: patient.age,
      patientGender: patient.gender,
      medicalNotes: patient.medicalNotes,
      professionalId: professional.id,
      professionalName: professional.fullName,
      specialty: professional.specialty,
      forWhom: forWhom,
      familyName: familyName,
      date: dateYmd,
      slotTime: slotTime,
      notes: notes,
      status: AppointmentStatus.pending,
      feePKR: professional.feePKR,
      isDemo: patient.isDemo || professional.isDemo,
    );
  }

  /// Atomic reschedule freeing old slotLock and acquiring new slotLock (§6.2).
  Future<void> rescheduleAppointmentTransaction({
    required Appointment existing,
    required String newDateYmd,
    required String newSlotTime,
    required String actorUid,
  }) async {
    final String oldLockId = SlotUtils.slotLockId(
        existing.professionalId, existing.date, existing.slotTime);
    final String newLockId = SlotUtils.slotLockId(
        existing.professionalId, newDateYmd, newSlotTime);

    final DocumentReference<Map<String, dynamic>> apptRef =
        _db.collection('appointments').doc(existing.id);
    final DocumentReference<Map<String, dynamic>> oldLockRef =
        _db.collection('slotLocks').doc(oldLockId);
    final DocumentReference<Map<String, dynamic>> newLockRef =
        _db.collection('slotLocks').doc(newLockId);

    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHistory = <Map<String, dynamic>>[
      ...existing.statusHistory,
      <String, dynamic>{
        'status': AppointmentStatus.pending.value,
        'at': nowIso,
        'by': actorUid,
        'reason': 'Rescheduled to $newDateYmd $newSlotTime',
      },
    ];

    await _db.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> newSnap =
          await tx.get(newLockRef);
      if (newSnap.exists && oldLockId != newLockId) {
        throw const SlotTakenException();
      }
      if (oldLockId != newLockId) {
        tx.delete(oldLockRef);
        tx.set(newLockRef, <String, dynamic>{
          'professionalId': existing.professionalId,
          'date': newDateYmd,
          'slotTime': newSlotTime,
          'appointmentId': existing.id,
          'patientId': existing.patientId,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
      tx.update(apptRef, <String, dynamic>{
        'date': newDateYmd,
        'slotTime': newSlotTime,
        'status': AppointmentStatus.pending.value,
        'statusHistory': nextHistory,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    try {
      final WriteBatch post = _db.batch();
      post.set(_db.collection('notifications').doc(), <String, dynamic>{
        'toUid': existing.professionalId,
        'toRole': UserRole.professional.value,
        'fromUid': actorUid,
        'type': NotificationType.newRequest.value,
        'title': const LocalizedText(
          en: 'Appointment Rescheduled',
          ur: 'اپائنٹمنٹ کا وقت تبدیل ہو گیا',
        ).toMap(),
        'body': LocalizedText(
          en: '${existing.patientName} moved booking ${existing.bookingId} to $newDateYmd at $newSlotTime.',
          ur: '${existing.patientName} نے بکنگ ${existing.bookingId} کو $newDateYmd کو $newSlotTime پر منتقل کیا ہے۔',
        ).toMap(),
        'refType': 'appointment',
        'refId': existing.id,
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
      });
      post.set(_db.collection('auditLogs').doc(), <String, dynamic>{
        'actorUid': actorUid,
        'actorRole': 'patient',
        'action': 'BOOKING_RESCHEDULED',
        'targetType': 'appointments',
        'targetId': existing.id,
        'summary':
            'Rescheduled ${existing.bookingId} from ${existing.date} ${existing.slotTime} to $newDateYmd $newSlotTime',
        'createdAt': FieldValue.serverTimestamp(),
      });
      await post.commit();
    } catch (_) {}

    await _scheduleReminderForSlot(
      appointmentId: existing.id,
      proName: existing.professionalName,
      dateYmd: newDateYmd,
      slotTime: newSlotTime,
    );
  }

  Future<void> cancelAppointment({
    required Appointment appointment,
    required String reason,
  }) async {
    final String uid = _auth.currentUser?.uid ?? appointment.patientId;
    final String nowIso = DateTime.now().toUtc().toIso8601String();
    final List<Map<String, dynamic>> nextHistory = <Map<String, dynamic>>[
      ...appointment.statusHistory,
      <String, dynamic>{
        'status': AppointmentStatus.cancelled.value,
        'at': nowIso,
        'by': uid,
        'reason': reason,
      },
    ];
    final String lockId = SlotUtils.slotLockId(
        appointment.professionalId, appointment.date, appointment.slotTime);

    final WriteBatch batch = _db.batch();
    batch.update(_db.collection('appointments').doc(appointment.id),
        <String, dynamic>{
      'status': AppointmentStatus.cancelled.value,
      'cancelReason': reason,
      'cancelledBy': 'patient',
      'statusHistory': nextHistory,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.delete(_db.collection('slotLocks').doc(lockId));
    batch.set(_db.collection('notifications').doc(), <String, dynamic>{
      'toUid': appointment.professionalId,
      'toRole': UserRole.professional.value,
      'fromUid': uid,
      'type': NotificationType.bookingCancelled.value,
      'title': const LocalizedText(
        en: 'Appointment Cancelled',
        ur: 'اپائنٹمنٹ منسوخ کر دی گئی',
      ).toMap(),
      'body': LocalizedText(
        en: '${appointment.patientName} cancelled ${appointment.date} at ${appointment.slotTime}. Reason: $reason',
        ur: '${appointment.patientName} نے ${appointment.date} (${appointment.slotTime}) کی اپائنٹمنٹ منسوخ کر دی۔ وجہ: $reason',
      ).toMap(),
      'refType': 'appointment',
      'refId': appointment.id,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(_db.collection('auditLogs').doc(), <String, dynamic>{
      'actorUid': uid,
      'actorRole': 'patient',
      'action': 'APPOINTMENT_CANCELLED_BY_PATIENT',
      'targetType': 'appointments',
      'targetId': appointment.id,
      'summary': 'Patient cancelled ${appointment.bookingId}: $reason',
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();

    await NativeBridge.cancelReminder(appointment.id);

    try {
      final String? token = await _auth.currentUser?.getIdToken();
      if (token != null) {
        await _api.notifyEvent(
          idToken: token,
          type: NotificationType.bookingCancelled.value,
          appointmentId: appointment.id,
          toUid: appointment.professionalId,
        );
      }
    } catch (_) {}
  }

  /// Atomic rating submission creating reviews/{appointmentId} and updating
  /// appointment.rating + professional aggregate rating (§6.3 & P10).
  Future<void> submitRatingTransaction({
    required Appointment appointment,
    required int stars,
    required String comment,
    required String patientName,
  }) async {
    final String cleanComment = comment.trim();
    final DocumentReference<Map<String, dynamic>> proRef =
        _db.collection('professionals').doc(appointment.professionalId);
    final DocumentReference<Map<String, dynamic>> apptRef =
        _db.collection('appointments').doc(appointment.id);
    final DocumentReference<Map<String, dynamic>> reviewRef =
        _db.collection('reviews').doc(appointment.id);

    await _db.runTransaction<void>((Transaction tx) async {
      final DocumentSnapshot<Map<String, dynamic>> proSnap =
          await tx.get(proRef);
      final Map<String, dynamic> proData = proSnap.data() ?? <String, dynamic>{};
      final double currentAvg =
          (proData['avgRating'] as num?)?.toDouble() ?? 0.0;
      final int currentCount = (proData['totalRatings'] as num?)?.toInt() ?? 0;

      final double nextAvg =
          SlotUtils.nextAverageRating(currentAvg, currentCount, stars);

      tx.set(reviewRef, <String, dynamic>{
        'id': appointment.id,
        'appointmentId': appointment.id,
        'patientId': appointment.patientId,
        'patientName': patientName,
        'professionalId': appointment.professionalId,
        'stars': stars,
        'comment': cleanComment,
        'isDemo': appointment.isDemo,
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(apptRef, <String, dynamic>{
        'rating': <String, dynamic>{
          'stars': stars,
          'comment': cleanComment,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });

      tx.update(proRef, <String, dynamic>{
        'avgRating': nextAvg,
        'totalRatings': currentCount + 1,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    try {
      await _db.collection('auditLogs').add(<String, dynamic>{
        'actorUid': appointment.patientId,
        'actorRole': 'patient',
        'action': 'RATING_SUBMITTED',
        'targetType': 'reviews',
        'targetId': appointment.id,
        'summary':
            'Patient rated ${appointment.professionalName} $stars/5 on ${appointment.bookingId}',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Future<void> markNotificationRead(String id) {
    return _db
        .collection('notifications')
        .doc(id)
        .update(<String, dynamic>{'read': true});
  }

  Future<void> markAllNotificationsRead(String uid) async {
    final QuerySnapshot<Map<String, dynamic>> qs = await _db
        .collection('notifications')
        .where('toUid', isEqualTo: uid)
        .where('read', isEqualTo: false)
        .get();
    if (qs.docs.isEmpty) return;
    final WriteBatch batch = _db.batch();
    for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in qs.docs) {
      batch.update(doc.reference, <String, dynamic>{'read': true});
    }
    await batch.commit();
  }

  Future<void> _scheduleReminderForSlot({
    required String appointmentId,
    required String proName,
    required String dateYmd,
    required String slotTime,
  }) async {
    try {
      final List<String> d = dateYmd.split('-');
      final List<String> t = slotTime.split(':');
      if (d.length != 3 || t.length != 2) return;
      final DateTime visitKarachi = DateTime.utc(
        int.parse(d[0]),
        int.parse(d[1]),
        int.parse(d[2]),
        int.parse(t[0]),
        int.parse(t[1]),
      ).subtract(SlotUtils.karachiOffset);
      final DateTime oneHourBefore =
          visitKarachi.subtract(const Duration(hours: 1));
      if (oneHourBefore.isAfter(DateTime.now().toUtc())) {
        await NativeBridge.scheduleReminder(
          id: appointmentId,
          title: 'Upcoming visit in 1 hour',
          body: 'Appointment with $proName at $slotTime',
          triggerMs: oneHourBefore.millisecondsSinceEpoch,
        );
      }
    } catch (_) {}
  }
}
