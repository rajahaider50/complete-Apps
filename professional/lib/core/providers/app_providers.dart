import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../services/professional_repository.dart';

final Provider<SharedPreferences> sharedPrefsProvider =
    Provider<SharedPreferences>((Ref ref) {
  throw UnimplementedError('Must be overridden in main()');
});

class LanguageNotifier extends Notifier<LanguageCode> {
  static const String _prefKey = 'homigo_pro_lang';

  @override
  LanguageCode build() {
    try {
      final SharedPreferences prefs = ref.watch(sharedPrefsProvider);
      return LanguageCode.fromString(prefs.getString(_prefKey));
    } catch (_) {
      return LanguageCode.en;
    }
  }

  Future<void> setLanguage(LanguageCode lang) async {
    state = lang;
    try {
      final SharedPreferences prefs = ref.read(sharedPrefsProvider);
      await prefs.setString(_prefKey, lang.code);
    } catch (_) {}
  }

  Future<void> toggle() =>
      setLanguage(state == LanguageCode.en ? LanguageCode.ur : LanguageCode.en);
}

final NotifierProvider<LanguageNotifier, LanguageCode> languageProvider =
    NotifierProvider<LanguageNotifier, LanguageCode>(LanguageNotifier.new);

final Provider<HomigoApiClient> apiClientProvider =
    Provider<HomigoApiClient>((Ref ref) {
  return HomigoApiClient(baseUrl: AppConfig.apiBaseUrl);
});

FirebaseFirestore resolveProFirestore() {
  final String dbId = AppConfig.firestoreDatabaseId.trim();
  if (dbId.isEmpty || dbId == '(default)') {
    return FirebaseFirestore.instance;
  }
  return FirebaseFirestore.instanceFor(app: Firebase.app(), databaseId: dbId);
}

final Provider<ProfessionalRepository> professionalRepositoryProvider =
    Provider<ProfessionalRepository>((Ref ref) {
  return ProfessionalRepository(
    firestore: resolveProFirestore(),
    auth: FirebaseAuth.instance,
    rtdb: FirebaseDatabase.instance,
    apiClient: ref.watch(apiClientProvider),
  );
});

final StreamProvider<bool> isOfflineProvider = StreamProvider<bool>((Ref ref) {
  return Connectivity().onConnectivityChanged.map((List<ConnectivityResult> r) {
    return r.every((ConnectivityResult item) => item == ConnectivityResult.none);
  });
});

final StreamProvider<User?> authUserProvider = StreamProvider<User?>((Ref ref) {
  return FirebaseAuth.instance.authStateChanges();
});

final StreamProvider<AppSettings> appSettingsProvider =
    StreamProvider<AppSettings>((Ref ref) {
  return ref.watch(professionalRepositoryProvider).watchAppSettings();
});

final StreamProvider<IntegrationsPublicConfig> integrationsConfigProvider =
    StreamProvider<IntegrationsPublicConfig>((Ref ref) {
  return ref.watch(professionalRepositoryProvider).watchIntegrationsConfig();
});

final StreamProvider<Professional?> currentProfessionalProvider =
    StreamProvider<Professional?>((Ref ref) {
  final AsyncValue<User?> userAsync = ref.watch(authUserProvider);
  final User? user = userAsync.valueOrNull;
  if (user == null) {
    return Stream<Professional?>.value(null);
  }
  return ref.watch(professionalRepositoryProvider).watchOwnProfile(user.uid);
});

final StreamProvider<List<Appointment>> proAppointmentsProvider =
    StreamProvider<List<Appointment>>((Ref ref) {
  final User? user = ref.watch(authUserProvider).valueOrNull;
  if (user == null) {
    return Stream<List<Appointment>>.value(const <Appointment>[]);
  }
  return ref.watch(professionalRepositoryProvider).watchAppointments(user.uid);
});

final StreamProvider<List<AppNotification>> proNotificationsProvider =
    StreamProvider<List<AppNotification>>((Ref ref) {
  final User? user = ref.watch(authUserProvider).valueOrNull;
  if (user == null) {
    return Stream<List<AppNotification>>.value(const <AppNotification>[]);
  }
  return ref.watch(professionalRepositoryProvider).watchNotifications(user.uid);
});

final StateProvider<bool> onlinePresenceProvider =
    StateProvider<bool>((Ref ref) => false);

final StateProvider<bool> isEditModeReapplyProvider =
    StateProvider<bool>((Ref ref) => false);
