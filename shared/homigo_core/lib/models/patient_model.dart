import 'common_models.dart';
import 'enums.dart';

class PatientConsents {
  const PatientConsents({
    required this.terms,
    required this.privacy,
    required this.at,
  });

  final bool terms;
  final bool privacy;
  final String at;

  factory PatientConsents.fromMap(Map<String, dynamic>? map) {
    return PatientConsents(
      terms: map?['terms'] == true,
      privacy: map?['privacy'] == true,
      at: (map?['at'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'terms': terms,
        'privacy': privacy,
        'at': at,
      };
}

class Patient {
  const Patient({
    required this.id,
    required this.fullName,
    required this.age,
    required this.gender,
    required this.city,
    required this.phone,
    this.medicalNotes,
    this.emergencyContact,
    this.avatarUrl,
    this.avatarStyle,
    this.languagePref = LanguageCode.en,
    this.consents,
    this.status = PatientStatus.active,
    this.totalBookings = 0,
    this.isDemo = false,
  });

  final String id;
  final String fullName;
  final int age;
  final Gender gender;
  final String city;
  final String phone;
  final String? medicalNotes;
  final EmergencyContact? emergencyContact;
  final String? avatarUrl;
  final String? avatarStyle;
  final LanguageCode languagePref;
  final PatientConsents? consents;
  final PatientStatus status;
  final int totalBookings;
  final bool isDemo;

  factory Patient.fromMap(Map<String, dynamic> map, {String? docId}) {
    return Patient(
      id: (map['id'] as String?) ?? docId ?? '',
      fullName: (map['fullName'] as String?) ?? '',
      age: (map['age'] as num?)?.toInt() ?? 0,
      gender: Gender.fromString(map['gender'] as String?),
      city: (map['city'] as String?) ?? 'Lahore',
      phone: (map['phone'] as String?) ?? '',
      medicalNotes: map['medicalNotes'] as String?,
      emergencyContact: map['emergencyContact'] is Map<String, dynamic>
          ? EmergencyContact.fromMap(
              map['emergencyContact'] as Map<String, dynamic>)
          : null,
      avatarUrl: map['avatarUrl'] as String?,
      avatarStyle: map['avatarStyle'] as String?,
      languagePref: LanguageCode.fromString(map['languagePref'] as String?),
      consents: map['consents'] is Map<String, dynamic>
          ? PatientConsents.fromMap(map['consents'] as Map<String, dynamic>)
          : null,
      status: PatientStatus.fromString(map['status'] as String?),
      totalBookings: (map['totalBookings'] as num?)?.toInt() ?? 0,
      isDemo: map['isDemo'] == true,
    );
  }
}

class FamilyMember {
  const FamilyMember({
    required this.id,
    required this.name,
    required this.relation,
    required this.age,
  });

  final String id;
  final String name;
  final String relation;
  final int age;

  factory FamilyMember.fromMap(Map<String, dynamic> map, {String? docId}) {
    return FamilyMember(
      id: (map['id'] as String?) ?? docId ?? '',
      name: (map['name'] as String?) ?? '',
      relation: (map['relation'] as String?) ?? '',
      age: (map['age'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'name': name,
        'relation': relation,
        'age': age,
      };
}
