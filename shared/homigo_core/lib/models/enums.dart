/// HOMIGO CARE shared enums & constants (§5 & §13.1).
/// Field strings and enum names match admin/src/types.ts 1:1.
enum LanguageCode {
  en('en'),
  ur('ur');

  const LanguageCode(this.code);
  final String code;

  static LanguageCode fromString(String? value) =>
      value == 'ur' ? LanguageCode.ur : LanguageCode.en;
}

enum Gender {
  male('MALE'),
  female('FEMALE'),
  other('OTHER');

  const Gender(this.value);
  final String value;

  static Gender fromString(String? value) => switch (value?.toUpperCase()) {
        'FEMALE' => Gender.female,
        'OTHER' => Gender.other,
        _ => Gender.male,
      };
}

enum UserRole {
  patient('patient'),
  professional('professional'),
  admin('admin');

  const UserRole(this.value);
  final String value;

  static UserRole fromString(String? value) => switch (value?.toLowerCase()) {
        'professional' => UserRole.professional,
        'admin' => UserRole.admin,
        _ => UserRole.patient,
      };
}

enum PatientStatus {
  active('ACTIVE'),
  suspended('SUSPENDED'),
  deleted('DELETED');

  const PatientStatus(this.value);
  final String value;

  static PatientStatus fromString(String? value) =>
      switch (value?.toUpperCase()) {
        'SUSPENDED' => PatientStatus.suspended,
        'DELETED' => PatientStatus.deleted,
        _ => PatientStatus.active,
      };
}

enum ProfessionalStatus {
  draft('DRAFT'),
  pending('PENDING'),
  approved('APPROVED'),
  rejected('REJECTED'),
  suspended('SUSPENDED'),
  deleted('DELETED');

  const ProfessionalStatus(this.value);
  final String value;

  static ProfessionalStatus fromString(String? value) =>
      switch (value?.toUpperCase()) {
        'DRAFT' => ProfessionalStatus.draft,
        'APPROVED' => ProfessionalStatus.approved,
        'REJECTED' => ProfessionalStatus.rejected,
        'SUSPENDED' => ProfessionalStatus.suspended,
        'DELETED' => ProfessionalStatus.deleted,
        _ => ProfessionalStatus.pending,
      };
}

enum ProfessionType {
  doctor('DOCTOR'),
  nurse('NURSE'),
  physiotherapist('PHYSIOTHERAPIST'),
  midwife('MIDWIFE'),
  homeCareAssistant('HOME_CARE_ASSISTANT'),
  other('OTHER');

  const ProfessionType(this.value);
  final String value;

  static ProfessionType fromString(String? value) =>
      switch (value?.toUpperCase()) {
        'NURSE' => ProfessionType.nurse,
        'PHYSIOTHERAPIST' => ProfessionType.physiotherapist,
        'MIDWIFE' => ProfessionType.midwife,
        'HOME_CARE_ASSISTANT' => ProfessionType.homeCareAssistant,
        'OTHER' => ProfessionType.other,
        _ => ProfessionType.doctor,
      };
}

enum WorkMode {
  home('HOME'),
  clinic('CLINIC'),
  both('BOTH');

  const WorkMode(this.value);
  final String value;

  static WorkMode fromString(String? value) => switch (value?.toUpperCase()) {
        'CLINIC' => WorkMode.clinic,
        'BOTH' => WorkMode.both,
        _ => WorkMode.home,
      };
}

enum DocumentType {
  cnic('CNIC'),
  license('LICENSE'),
  degree('DEGREE');

  const DocumentType(this.value);
  final String value;

  static DocumentType fromString(String? value) =>
      switch (value?.toUpperCase()) {
        'LICENSE' => DocumentType.license,
        'DEGREE' => DocumentType.degree,
        _ => DocumentType.cnic,
      };
}

enum AppointmentStatus {
  pending('PENDING'),
  confirmed('CONFIRMED'),
  declined('DECLINED'),
  completed('COMPLETED'),
  cancelled('CANCELLED');

  const AppointmentStatus(this.value);
  final String value;

  static AppointmentStatus fromString(String? value) =>
      switch (value?.toUpperCase()) {
        'CONFIRMED' => AppointmentStatus.confirmed,
        'DECLINED' => AppointmentStatus.declined,
        'COMPLETED' => AppointmentStatus.completed,
        'CANCELLED' => AppointmentStatus.cancelled,
        _ => AppointmentStatus.pending,
      };
}

enum ForWhom {
  self('SELF'),
  family('FAMILY');

  const ForWhom(this.value);
  final String value;

  static ForWhom fromString(String? value) =>
      value?.toUpperCase() == 'FAMILY' ? ForWhom.family : ForWhom.self;
}

enum NotificationType {
  bookingConfirmed('BOOKING_CONFIRMED'),
  bookingDeclined('BOOKING_DECLINED'),
  bookingCancelled('BOOKING_CANCELLED'),
  reminder('REMINDER'),
  proApproved('PRO_APPROVED'),
  proRejected('PRO_REJECTED'),
  proSuspended('PRO_SUSPENDED'),
  newRequest('NEW_REQUEST'),
  proUnavailable('PRO_UNAVAILABLE');

  const NotificationType(this.value);
  final String value;

  static NotificationType fromString(String? value) =>
      switch (value?.toUpperCase()) {
        'BOOKING_CONFIRMED' => NotificationType.bookingConfirmed,
        'BOOKING_DECLINED' => NotificationType.bookingDeclined,
        'BOOKING_CANCELLED' => NotificationType.bookingCancelled,
        'REMINDER' => NotificationType.reminder,
        'PRO_APPROVED' => NotificationType.proApproved,
        'PRO_REJECTED' => NotificationType.proRejected,
        'PRO_SUSPENDED' => NotificationType.proSuspended,
        'PRO_UNAVAILABLE' => NotificationType.proUnavailable,
        _ => NotificationType.newRequest,
      };
}

/// Static constants strictly synced with §13.1 and admin/src/types.ts.
abstract final class HomigoConstants {
  static const List<String> cities = <String>[
    'Lahore',
    'Karachi',
    'Islamabad',
    'Rawalpindi',
  ];

  static const Map<ProfessionType, List<String>> specialtiesByType =
      <ProfessionType, List<String>>{
    ProfessionType.doctor: <String>[
      'General Physician',
      'Pediatrician',
      'Cardiologist',
      'Dermatologist',
      'Gynecologist',
      'Orthopedic',
    ],
    ProfessionType.nurse: <String>[
      'General Nurse',
      'Home Care Nurse',
      'ICU Nurse',
      'Elderly Care Nurse',
    ],
    ProfessionType.physiotherapist: <String>[
      'Sports Physio',
      'Neuro Physio',
      'Ortho Physio',
      'Geriatric Physio',
    ],
    ProfessionType.midwife: <String>['Midwife'],
    ProfessionType.homeCareAssistant: <String>['Home Care Assistant'],
    ProfessionType.other: <String>['Lab Assistant'],
  };

  static const List<String> demoPhones = <String>[
    '0300-1234567',
    '0301-7654321',
    '0302-1112223',
  ];

  static const List<String> declineReasons = <String>[
    'Schedule conflict at this time',
    'Outside current service area',
    'Slot no longer available',
    'Unable to take new visits right now',
    'Other',
  ];

  static const List<String> cancelReasons = <String>[
    'Personal emergency',
    'Schedule changed',
    'Patient requested cancellation',
    'Unable to travel to location',
    'Other',
  ];

  static const String defaultDisclaimerEn =
      'HOMIGO CARE is a school prototype for a pitching competition. It is NOT a real medical service and does NOT provide real medical advice. For real health issues, please consult a licensed doctor.';
  static const String defaultDisclaimerUr =
      'ہوم گو کیئر ایک اسکول پروٹوٹائپ ہے جو پچنگ مقابلے کے لیے بنایا گیا ہے۔ یہ کوئی حقیقی طبی سروس نہیں ہے اور حقیقی طبی مشورہ فراہم نہیں کرتا۔ صحت کے حقیقی مسائل کے لیے براہِ کرم مستند ڈاکٹر سے رجوع کریں۔';
}
