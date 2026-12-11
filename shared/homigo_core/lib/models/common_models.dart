import 'enums.dart';

/// Bilingual EN/UR text pair stored in Firestore notifications and settings.
class LocalizedText {
  const LocalizedText({
    required this.en,
    required this.ur,
  });

  final String en;
  final String ur;

  factory LocalizedText.fromMap(
    Map<String, dynamic>? map, {
    String fallbackEn = '',
    String fallbackUr = '',
  }) {
    return LocalizedText(
      en: (map?['en'] as String?) ?? fallbackEn,
      ur: (map?['ur'] as String?) ?? fallbackUr,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'en': en,
        'ur': ur,
      };

  String resolve(LanguageCode lang) =>
      lang == LanguageCode.ur && ur.trim().isNotEmpty ? ur : en;
}

class EmergencyContact {
  const EmergencyContact({
    required this.name,
    required this.phone,
  });

  final String name;
  final String phone;

  factory EmergencyContact.fromMap(Map<String, dynamic>? map) {
    return EmergencyContact(
      name: (map?['name'] as String?) ?? '',
      phone: (map?['phone'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'name': name,
        'phone': phone,
      };
}

class StatusHistoryEntry {
  const StatusHistoryEntry({
    required this.status,
    required this.at,
    required this.by,
    this.reason,
  });

  final String status;
  final String at;
  final String by;
  final String? reason;

  factory StatusHistoryEntry.fromMap(Map<String, dynamic> map) {
    return StatusHistoryEntry(
      status: (map['status'] as String?) ?? '',
      at: (map['at'] as String?) ?? '',
      by: (map['by'] as String?) ?? '',
      reason: map['reason'] as String?,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'status': status,
        'at': at,
        'by': by,
        if (reason != null && reason!.isNotEmpty) 'reason': reason,
      };
}

class AppSettings {
  const AppSettings({
    this.demoMode = true,
    this.demoPhones = HomigoConstants.demoPhones,
    this.allowEarlyComplete = true,
    this.defaultLanguage = LanguageCode.en,
    this.disclaimer = const LocalizedText(
      en: HomigoConstants.defaultDisclaimerEn,
      ur: HomigoConstants.defaultDisclaimerUr,
    ),
    this.emergencyNumber = '1122',
    this.maintenanceMessage,
    this.notifyEmail = true,
    this.notifyWhatsapp = false,
  });

  final bool demoMode;
  final List<String> demoPhones;
  final bool allowEarlyComplete;
  final LanguageCode defaultLanguage;
  final LocalizedText disclaimer;
  final String emergencyNumber;
  final String? maintenanceMessage;
  final bool notifyEmail;
  final bool notifyWhatsapp;

  factory AppSettings.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const AppSettings();
    final List<dynamic>? rawPhones = map['demoPhones'] as List<dynamic>?;
    return AppSettings(
      demoMode: map['demoMode'] != false,
      demoPhones: rawPhones == null
          ? HomigoConstants.demoPhones
          : rawPhones.map((dynamic e) => e.toString()).toList(),
      allowEarlyComplete: map['allowEarlyComplete'] == true,
      defaultLanguage:
          LanguageCode.fromString(map['defaultLanguage'] as String?),
      disclaimer: LocalizedText.fromMap(
        map['disclaimer'] as Map<String, dynamic>?,
        fallbackEn: HomigoConstants.defaultDisclaimerEn,
        fallbackUr: HomigoConstants.defaultDisclaimerUr,
      ),
      emergencyNumber: (map['emergencyNumber'] as String?) ?? '1122',
      maintenanceMessage: map['maintenanceMessage'] as String?,
      notifyEmail: map['notifyEmail'] != false,
      notifyWhatsapp: map['notifyWhatsapp'] == true,
    );
  }
}

class IntegrationsPublicConfig {
  const IntegrationsPublicConfig({
    this.cloudinaryCloudName = '',
    this.cloudinaryPresets = '',
  });

  final String cloudinaryCloudName;
  final String cloudinaryPresets;

  factory IntegrationsPublicConfig.fromMap(Map<String, dynamic>? map) {
    final Map<String, dynamic>? cloud =
        map?['cloudinary'] as Map<String, dynamic>?;
    return IntegrationsPublicConfig(
      cloudinaryCloudName: (cloud?['cloudName'] as String?) ?? '',
      cloudinaryPresets: (cloud?['presets'] as String?) ?? '',
    );
  }
}
