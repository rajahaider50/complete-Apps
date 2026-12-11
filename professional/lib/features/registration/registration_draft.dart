import 'dart:convert';

import 'package:homigo_core/homigo_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Locally persisted registration draft so a mid-form crash or restart loses
/// nothing (D2–D4 rule).
class RegistrationDraft {
  RegistrationDraft({
    this.fullName = '',
    this.gender = Gender.female,
    this.city = 'Lahore',
    this.ageText = '',
    this.email = '',
    this.photoUrl = '',
    this.photoPublicId = '',
    this.professionType = ProfessionType.doctor,
    this.specialty = 'General Physician',
    this.licenseNo = '',
    this.experienceYears = 1,
    this.workMode = WorkMode.home,
    this.feePkrText = '',
    this.bio = '',
    this.documents = const <ProfessionalDocument>[],
  });

  String fullName;
  Gender gender;
  String city;
  String ageText;
  String email;
  String photoUrl;
  String photoPublicId;
  ProfessionType professionType;
  String specialty;
  String licenseNo;
  int experienceYears;
  WorkMode workMode;
  String feePkrText;
  String bio;
  List<ProfessionalDocument> documents;

  static String _storageKey(String uid) => 'homigo_pro_reg_draft_$uid';

  factory RegistrationDraft.fromProfessional(Professional pro) {
    return RegistrationDraft(
      fullName: pro.fullName,
      gender: pro.gender,
      city: HomigoConstants.cities.contains(pro.city) ? pro.city : 'Lahore',
      ageText: pro.age > 0 ? pro.age.toString() : '',
      email: pro.email ?? '',
      photoUrl: pro.photoUrl,
      photoPublicId: pro.photoPublicId,
      professionType: pro.professionType,
      specialty: pro.specialty.isNotEmpty
          ? pro.specialty
          : (HomigoConstants.specialtiesByType[pro.professionType]?.first ??
              'General Physician'),
      licenseNo: pro.licenseNo ?? '',
      experienceYears: pro.experienceYears,
      workMode: pro.workMode,
      feePkrText: pro.feePKR != null ? pro.feePKR.toString() : '',
      bio: pro.bio ?? '',
      documents: List<ProfessionalDocument>.from(pro.documents),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fullName': fullName,
        'gender': gender.value,
        'city': city,
        'ageText': ageText,
        'email': email,
        'photoUrl': photoUrl,
        'photoPublicId': photoPublicId,
        'professionType': professionType.value,
        'specialty': specialty,
        'licenseNo': licenseNo,
        'experienceYears': experienceYears,
        'workMode': workMode.value,
        'feePkrText': feePkrText,
        'bio': bio,
        'documents':
            documents.map((ProfessionalDocument d) => d.toMap()).toList(),
      };

  factory RegistrationDraft.fromJson(Map<String, dynamic> json) {
    final List<dynamic> rawDocs =
        (json['documents'] as List<dynamic>?) ?? <dynamic>[];
    final ProfessionType pType =
        ProfessionType.fromString(json['professionType'] as String?);
    final List<String> allowedSpecs =
        HomigoConstants.specialtiesByType[pType] ?? <String>['General Physician'];
    final String rawSpec = (json['specialty'] as String?) ?? allowedSpecs.first;
    return RegistrationDraft(
      fullName: (json['fullName'] as String?) ?? '',
      gender: Gender.fromString(json['gender'] as String?),
      city: HomigoConstants.cities.contains(json['city'])
          ? (json['city'] as String)
          : 'Lahore',
      ageText: (json['ageText'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      photoUrl: (json['photoUrl'] as String?) ?? '',
      photoPublicId: (json['photoPublicId'] as String?) ?? '',
      professionType: pType,
      specialty: allowedSpecs.contains(rawSpec) ? rawSpec : allowedSpecs.first,
      licenseNo: (json['licenseNo'] as String?) ?? '',
      experienceYears: (json['experienceYears'] as num?)?.toInt() ?? 1,
      workMode: WorkMode.fromString(json['workMode'] as String?),
      feePkrText: (json['feePkrText'] as String?) ?? '',
      bio: (json['bio'] as String?) ?? '',
      documents: rawDocs
          .whereType<Map<String, dynamic>>()
          .map(ProfessionalDocument.fromMap)
          .toList(),
    );
  }

  Future<void> save(SharedPreferences prefs, String uid) async {
    await prefs.setString(_storageKey(uid), jsonEncode(toJson()));
  }

  static RegistrationDraft? load(SharedPreferences prefs, String uid) {
    final String? raw = prefs.getString(_storageKey(uid));
    if (raw == null || raw.isEmpty) return null;
    try {
      return RegistrationDraft.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear(SharedPreferences prefs, String uid) async {
    await prefs.remove(_storageKey(uid));
  }
}
