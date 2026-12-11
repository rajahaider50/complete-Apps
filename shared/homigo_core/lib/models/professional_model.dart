import 'enums.dart';

class AvailabilitySchedule {
  const AvailabilitySchedule({
    this.days = const <int>[1, 2, 3, 4, 5, 6],
    this.startTime = '10:00',
    this.endTime = '18:00',
    this.slotMinutes = 30,
    this.offDates = const <String>[],
  });

  final List<int> days; // 1 (Mon) .. 7 (Sun)
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final int slotMinutes; // 15 | 30 | 45 | 60
  final List<String> offDates; // yyyy-MM-dd

  factory AvailabilitySchedule.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const AvailabilitySchedule();
    final List<dynamic>? rawDays = map['days'] as List<dynamic>?;
    final List<dynamic>? rawOff = map['offDates'] as List<dynamic>?;
    final int slot = (map['slotMinutes'] as num?)?.toInt() ?? 30;
    return AvailabilitySchedule(
      days: rawDays == null
          ? const <int>[1, 2, 3, 4, 5, 6]
          : rawDays.map((dynamic e) => (e as num).toInt()).toList(),
      startTime: (map['startTime'] as String?) ?? '10:00',
      endTime: (map['endTime'] as String?) ?? '18:00',
      slotMinutes: const <int>[15, 30, 45, 60].contains(slot) ? slot : 30,
      offDates: rawOff == null
          ? const <String>[]
          : rawOff.map((dynamic e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'days': days,
        'startTime': startTime,
        'endTime': endTime,
        'slotMinutes': slotMinutes,
        'offDates': offDates,
      };

  AvailabilitySchedule copyWith({
    List<int>? days,
    String? startTime,
    String? endTime,
    int? slotMinutes,
    List<String>? offDates,
  }) {
    return AvailabilitySchedule(
      days: days ?? this.days,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      slotMinutes: slotMinutes ?? this.slotMinutes,
      offDates: offDates ?? this.offDates,
    );
  }
}

class ProfessionalDocument {
  const ProfessionalDocument({
    required this.type,
    required this.fileName,
    required this.publicId,
    required this.uploadedAt,
  });

  final DocumentType type;
  final String fileName;
  final String publicId;
  final String uploadedAt;

  factory ProfessionalDocument.fromMap(Map<String, dynamic> map) {
    return ProfessionalDocument(
      type: DocumentType.fromString(map['type'] as String?),
      fileName: (map['fileName'] as String?) ?? '',
      publicId: (map['publicId'] as String?) ?? '',
      uploadedAt: (map['uploadedAt'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'type': type.value,
        'fileName': fileName,
        'publicId': publicId,
        'uploadedAt': uploadedAt,
      };
}

class Professional {
  const Professional({
    required this.id,
    required this.fullName,
    required this.phone,
    this.email,
    required this.gender,
    required this.city,
    required this.age,
    required this.photoUrl,
    required this.photoPublicId,
    required this.professionType,
    required this.specialty,
    this.licenseNo,
    required this.experienceYears,
    required this.workMode,
    this.feePKR,
    this.bio,
    this.availability = const AvailabilitySchedule(),
    this.acceptingBookings = true,
    this.documents = const <ProfessionalDocument>[],
    this.status = ProfessionalStatus.pending,
    this.rejectionReason,
    this.suspendReason,
    this.statusHistory = const <Map<String, dynamic>>[],
    this.avgRating = 0,
    this.totalRatings = 0,
    this.searchName = '',
    this.isDemo = false,
  });

  final String id;
  final String fullName;
  final String phone;
  final String? email;
  final Gender gender;
  final String city;
  final int age;
  final String photoUrl;
  final String photoPublicId;
  final ProfessionType professionType;
  final String specialty;
  final String? licenseNo;
  final int experienceYears;
  final WorkMode workMode;
  final int? feePKR;
  final String? bio;
  final AvailabilitySchedule availability;
  final bool acceptingBookings;
  final List<ProfessionalDocument> documents;
  final ProfessionalStatus status;
  final String? rejectionReason;
  final String? suspendReason;
  final List<Map<String, dynamic>> statusHistory;
  final double avgRating;
  final int totalRatings;
  final String searchName;
  final bool isDemo;

  factory Professional.fromMap(Map<String, dynamic> map, {String? docId}) {
    final List<dynamic> rawDocs =
        (map['documents'] as List<dynamic>?) ?? <dynamic>[];
    final List<dynamic> rawHist =
        (map['statusHistory'] as List<dynamic>?) ?? <dynamic>[];
    return Professional(
      id: (map['id'] as String?) ?? docId ?? '',
      fullName: (map['fullName'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      email: map['email'] as String?,
      gender: Gender.fromString(map['gender'] as String?),
      city: (map['city'] as String?) ?? 'Lahore',
      age: (map['age'] as num?)?.toInt() ?? 0,
      photoUrl: (map['photoUrl'] as String?) ?? '',
      photoPublicId: (map['photoPublicId'] as String?) ?? '',
      professionType: ProfessionType.fromString(map['professionType'] as String?),
      specialty: (map['specialty'] as String?) ?? 'General Physician',
      licenseNo: map['licenseNo'] as String?,
      experienceYears: (map['experienceYears'] as num?)?.toInt() ?? 0,
      workMode: WorkMode.fromString(map['workMode'] as String?),
      feePKR: (map['feePKR'] as num?)?.toInt(),
      bio: map['bio'] as String?,
      availability: AvailabilitySchedule.fromMap(
          map['availability'] as Map<String, dynamic>?),
      acceptingBookings: map['acceptingBookings'] != false,
      documents: rawDocs
          .whereType<Map<String, dynamic>>()
          .map(ProfessionalDocument.fromMap)
          .toList(),
      status: ProfessionalStatus.fromString(map['status'] as String?),
      rejectionReason: map['rejectionReason'] as String?,
      suspendReason: map['suspendReason'] as String?,
      statusHistory: rawHist.whereType<Map<String, dynamic>>().toList(),
      avgRating: (map['avgRating'] as num?)?.toDouble() ?? 0.0,
      totalRatings: (map['totalRatings'] as num?)?.toInt() ?? 0,
      searchName: (map['searchName'] as String?) ?? '',
      isDemo: map['isDemo'] == true,
    );
  }

  Map<String, dynamic> toProfileUpdateMap() => <String, dynamic>{
        'fullName': fullName.trim(),
        if (email != null && email!.trim().isNotEmpty)
          'email': email!.trim()
        else
          'email': null,
        'gender': gender.value,
        'city': city,
        'age': age,
        'photoUrl': photoUrl,
        'photoPublicId': photoPublicId,
        'professionType': professionType.value,
        'specialty': specialty,
        if (licenseNo != null && licenseNo!.trim().isNotEmpty)
          'licenseNo': licenseNo!.trim()
        else
          'licenseNo': null,
        'experienceYears': experienceYears,
        'workMode': workMode.value,
        'feePKR': feePKR,
        'bio': bio?.trim(),
        'availability': availability.toMap(),
        'acceptingBookings': acceptingBookings,
        'documents': documents.map((ProfessionalDocument d) => d.toMap()).toList(),
        'searchName': fullName.trim().toLowerCase(),
      };

  Professional copyWith({
    String? fullName,
    String? email,
    Gender? gender,
    String? city,
    int? age,
    String? photoUrl,
    String? photoPublicId,
    ProfessionType? professionType,
    String? specialty,
    String? licenseNo,
    int? experienceYears,
    WorkMode? workMode,
    int? feePKR,
    bool clearFee = false,
    String? bio,
    AvailabilitySchedule? availability,
    bool? acceptingBookings,
    List<ProfessionalDocument>? documents,
    ProfessionalStatus? status,
  }) {
    return Professional(
      id: id,
      fullName: fullName ?? this.fullName,
      phone: phone,
      email: email ?? this.email,
      gender: gender ?? this.gender,
      city: city ?? this.city,
      age: age ?? this.age,
      photoUrl: photoUrl ?? this.photoUrl,
      photoPublicId: photoPublicId ?? this.photoPublicId,
      professionType: professionType ?? this.professionType,
      specialty: specialty ?? this.specialty,
      licenseNo: licenseNo ?? this.licenseNo,
      experienceYears: experienceYears ?? this.experienceYears,
      workMode: workMode ?? this.workMode,
      feePKR: clearFee ? null : (feePKR ?? this.feePKR),
      bio: bio ?? this.bio,
      availability: availability ?? this.availability,
      acceptingBookings: acceptingBookings ?? this.acceptingBookings,
      documents: documents ?? this.documents,
      status: status ?? this.status,
      rejectionReason: rejectionReason,
      suspendReason: suspendReason,
      statusHistory: statusHistory,
      avgRating: avgRating,
      totalRatings: totalRatings,
      searchName: (fullName ?? this.fullName).trim().toLowerCase(),
      isDemo: isDemo,
    );
  }
}
