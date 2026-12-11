import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/providers/app_providers.dart';
import 'core/router/app_router.dart';
import 'core/services/fcm_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  final SharedPreferences prefs = await SharedPreferences.getInstance();

  String? firebaseInitError;
  try {
    await Firebase.initializeApp();
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
    );
    await FcmService.initOptional();
  } catch (e) {
    firebaseInitError = e.toString();
  }

  runApp(
    ProviderScope(
      overrides: <Override>[
        sharedPrefsProvider.overrideWithValue(prefs),
      ],
      child: HomigoProfessionalApp(firebaseInitError: firebaseInitError),
    ),
  );
}

class HomigoProfessionalApp extends ConsumerWidget {
  const HomigoProfessionalApp({
    super.key,
    this.firebaseInitError,
  });

  final String? firebaseInitError;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Locale locale = Locale(lang.code);

    if (firebaseInitError != null) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Homigo Care Pro',
        theme: HomigoTheme.light(locale: locale),
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: HomigoCard(
                  borderColor: HomigoColors.error.withValues(alpha: 0.4),
                  color: HomigoColors.errorTint,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        LucideIcons.triangleAlert,
                        size: 36,
                        color: HomigoColors.error,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Firebase Setup Required',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Place google-services.json inside professional/android/app/ '
                        'to connect this build to Firebase.\n\n$firebaseInitError',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Homigo Care Pro',
      locale: locale,
      supportedLocales: const <Locale>[
        Locale('en'),
        Locale('ur'),
      ],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: HomigoTheme.light(locale: locale),
      routerConfig: router,
      builder: (BuildContext context, Widget? child) {
        return Directionality(
          textDirection:
              lang == LanguageCode.ur ? TextDirection.rtl : TextDirection.ltr,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
