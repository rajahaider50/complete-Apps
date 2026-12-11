import 'common_models.dart';
import 'enums.dart';

class AppointmentRating {
  const AppointmentRating({
    required this.stars,
    required this.comment,
  });

  final int stars;
  final String comment;

  factory AppointmentRating.fromMap(Map<String, dynamic> map) {
    return AppointmentRating(
      stars: (map['stars'] as num?)?.toInt() ?? 0,
      comment: (map['comment'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'stars': stars,
        'comment': comment,
      };
}

class Appointment {
  const Appointment({
    required this.id,
    required this.bookingId,
    required this.patientId,
    required this.patientName,
    this.patientAge,
    this.patientGender,
    this.medicalNotes,
    required this.professionalId,
    required this.professionalName,
    required this.specialty,
    required this.forWhom,
    this.familyName,
    required this.date,
    required this.slotTime,
    this.notes,
    required this.status,
    this.cancelReason,
    this.declineReason,
    this.cancelledBy,
    this.proUnavailable = false,
    this.rating,
    this.feePKR,
    this.statusHistory = const <Map<String, dynamic>>[],
    this.isDemo = false,
  });

  final String id;
  final String bookingId;
  final String patientId;
  final String patientName;
  final int? patientAge;
  final Gender? patientGender;
  final String? medicalNotes;
  final String professionalId;
  final String professionalName;
  final String specialty;
  final ForWhom forWhom;
  final String? familyName;
  final String date; // yyyy-MM-dd
  final String slotTime; // HH:mm
  final String? notes;
  final AppointmentStatus status;
  final String? cancelReason;
  final String? declineReason;
  final String? cancelledBy;
  final bool proUnavailable;
  final AppointmentRating? rating;
  final int? feePKR;
  final List<Map<String, dynamic>> statusHistory;
  final bool isDemo;

  factory Appointment.fromMap(Map<String, dynamic> map, {String? docId}) {
    final List<dynamic> rawHist =
        (map['statusHistory'] as List<dynamic>?) ?? <dynamic>[];
    return Appointment(
      id: (map['id'] as String?) ?? docId ?? '',
      bookingId: (map['bookingId'] as String?) ?? '',
      patientId: (map['patientId'] as String?) ?? '',
      patientName: (map['patientName'] as String?) ?? 'Patient',
      patientAge: (map['patientAge'] as num?)?.toInt(),
      patientGender: map['patientGender'] != null
          ? Gender.fromString(map['patientGender'] as String?)
          : null,
      medicalNotes: map['medicalNotes'] as String?,
      professionalId: (map['professionalId'] as String?) ?? '',
      professionalName: (map['professionalName'] as String?) ?? '',
      specialty: (map['specialty'] as String?) ?? '',
      forWhom: ForWhom.fromString(map['forWhom'] as String?),
      familyName: map['familyName'] as String?,
      date: (map['date'] as String?) ?? '',
      slotTime: (map['slotTime'] as String?) ?? '',
      notes: map['notes'] as String?,
      status: AppointmentStatus.fromString(map['status'] as String?),
      cancelReason: map['cancelReason'] as String?,
      declineReason: map['declineReason'] as String?,
      cancelledBy: map['cancelledBy'] as String?,
      proUnavailable: map['proUnavailable'] == true,
      rating: map['rating'] is Map<String, dynamic>
          ? AppointmentRating.fromMap(map['rating'] as Map<String, dynamic>)
          : null,
      feePKR: (map['feePKR'] as num?)?.toInt(),
      statusHistory: rawHist.whereType<Map<String, dynamic>>().toList(),
      isDemo: map['isDemo'] == true,
    );
  }
}

class Review {
  const Review({
    required this.id,
    required this.appointmentId,
    required this.patientId,
    required this.patientName,
    required this.professionalId,
    required this.stars,
    required this.comment,
    this.isDemo = false,
  });

  final String id;
  final String appointmentId;
  final String patientId;
  final String patientName;
  final String professionalId;
  final int stars;
  final String comment;
  final bool isDemo;

  factory Review.fromMap(Map<String, dynamic> map, {String? docId}) {
    return Review(
      id: (map['id'] as String?) ?? docId ?? '',
      appointmentId: (map['appointmentId'] as String?) ?? '',
      patientId: (map['patientId'] as String?) ?? '',
      patientName: (map['patientName'] as String?) ?? 'Patient',
      professionalId: (map['professionalId'] as String?) ?? '',
      stars: (map['stars'] as num?)?.toInt() ?? 5,
      comment: (map['comment'] as String?) ?? '',
      isDemo: map['isDemo'] == true,
    );
  }
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.toUid,
    required this.toRole,
    required this.fromUid,
    required this.type,
    required this.title,
    required this.body,
    required this.refType,
    required this.refId,
    required this.read,
    this.createdAtMs,
  });

  final String id;
  final String toUid;
  final UserRole toRole;
  final String fromUid;
  final NotificationType type;
  final LocalizedText title;
  final LocalizedText body;
  final String refType;
  final String refId;
  final bool read;
  final int? createdAtMs;

  factory AppNotification.fromMap(
    Map<String, dynamic> map, {
    String? docId,
    int? createdAtMillis,
  }) {
    return AppNotification(
      id: (map['id'] as String?) ?? docId ?? '',
      toUid: (map['toUid'] as String?) ?? '',
      toRole: UserRole.fromString(map['toRole'] as String?),
      fromUid: (map['fromUid'] as String?) ?? '',
      type: NotificationType.fromString(map['type'] as String?),
      title: LocalizedText.fromMap(map['title'] as Map<String, dynamic>?),
      body: LocalizedText.fromMap(map['body'] as Map<String, dynamic>?),
      refType: (map['refType'] as String?) ?? 'appointment',
      refId: (map['refId'] as String?) ?? '',
      read: map['read'] == true,
      createdAtMs: createdAtMillis,
    );
  }
}
