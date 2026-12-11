import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homigo_professional/core/providers/app_providers.dart';
import 'package:homigo_professional/features/auth/login_screen.dart';
import 'package:homigo_professional/features/registration/registration_draft.dart';
import 'package:homigo_professional/features/status/status_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RegistrationDraft persistence', () {
    test('saves and restores draft round-trip cleanly', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      final RegistrationDraft draft = RegistrationDraft(
        fullName: 'Dr. Ayesha Tariq',
        gender: Gender.female,
        city: 'Karachi',
        ageText: '33',
        photoUrl: 'https://res.cloudinary.com/demo/image/upload/pro.jpg',
        photoPublicId: 'homigo/photos/u1',
        professionType: ProfessionType.doctor,
        specialty: 'Pediatrician',
        licenseNo: 'PMDC-55123',
        experienceYears: 7,
        workMode: WorkMode.both,
        feePkrText: '2000',
        bio: 'Experienced pediatrician offering home visits.',
      );

      await draft.save(prefs, 'uid_123');
      final RegistrationDraft? loaded = RegistrationDraft.load(prefs, 'uid_123');

      expect(loaded, isNotNull);
      expect(loaded!.fullName, 'Dr. Ayesha Tariq');
      expect(loaded.city, 'Karachi');
      expect(loaded.specialty, 'Pediatrician');
      expect(loaded.workMode, WorkMode.both);
      expect(loaded.feePkrText, '2000');

      await RegistrationDraft.clear(prefs, 'uid_123');
      expect(RegistrationDraft.load(prefs, 'uid_123'), isNull);
    });
  });

  group('LoginScreen (D1)', () {
    testWidgets('renders +92 phone box, validates bad phone, and toggles EN/UR',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sharedPrefsProvider.overrideWithValue(prefs),
            isOfflineProvider.overrideWith((_) => Stream<bool>.value(false)),
            appSettingsProvider.overrideWith(
              (_) => Stream<AppSettings>.value(const AppSettings()),
            ),
          ],
          child: Consumer(
            builder: (BuildContext context, WidgetRef ref, _) {
              final LanguageCode lang = ref.watch(languageProvider);
              return MaterialApp(
                theme: HomigoTheme.light(locale: Locale(lang.code)),
                home: Directionality(
                  textDirection: lang == LanguageCode.ur
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                  child: const LoginScreen(),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('+92'), findsOneWidget);
      expect(find.text(HomigoStrings.tr(LanguageCode.en, 'send_otp')),
          findsOneWidget);

      // Submit invalid phone -> localized error shown
      await tester.tap(find.text(HomigoStrings.tr(LanguageCode.en, 'send_otp')));
      await tester.pump();
      expect(find.text(HomigoStrings.tr(LanguageCode.en, 'phone_invalid')),
          findsOneWidget);

      // Toggle to UR -> Urdu button text appears & RTL applies
      await tester.tap(find.text('UR'));
      await tester.pumpAndSettle();
      expect(find.text(HomigoStrings.tr(LanguageCode.ur, 'send_otp')),
          findsOneWidget);
    });
  });

  group('StatusScreen (D5)', () {
    Professional makePro(ProfessionalStatus status, {String? reason}) {
      return Professional(
        id: 'pro_test_1',
        fullName: 'Nurse Sana Malik',
        phone: '+923021112223',
        gender: Gender.female,
        city: 'Lahore',
        age: 29,
        photoUrl: '',
        photoPublicId: '',
        professionType: ProfessionType.nurse,
        specialty: 'Home Care Nurse',
        experienceYears: 4,
        workMode: WorkMode.home,
        status: status,
        rejectionReason: reason,
        isDemo: true,
      );
    }

    Future<void> pumpStatus(
      WidgetTester tester,
      Professional pro,
    ) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sharedPrefsProvider.overrideWithValue(prefs),
            isOfflineProvider.overrideWith((_) => Stream<bool>.value(false)),
            proNotificationsProvider.overrideWith(
              (_) => Stream<List<AppNotification>>.value(const <AppNotification>[]),
            ),
            currentProfessionalProvider.overrideWith(
              (_) => Stream<Professional?>.value(pro),
            ),
          ],
          child: MaterialApp(
            theme: HomigoTheme.light(),
            home: const StatusScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
    }

    testWidgets('shows Under review banner when PENDING',
        (WidgetTester tester) async {
      await pumpStatus(tester, makePro(ProfessionalStatus.pending));
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'under_review')),
        findsOneWidget,
      );
      expect(find.text('DEMO'), findsOneWidget);
    });

    testWidgets('shows live celebration & actions when APPROVED',
        (WidgetTester tester) async {
      await pumpStatus(tester, makePro(ProfessionalStatus.approved));
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'you_are_live')),
        findsOneWidget,
      );
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'set_availability')),
        findsOneWidget,
      );
    });

    testWidgets('shows rejection reason & Fix & Re-apply when REJECTED',
        (WidgetTester tester) async {
      await pumpStatus(
        tester,
        makePro(ProfessionalStatus.rejected, reason: 'Upload clearer demo doc'),
      );
      expect(find.text('Upload clearer demo doc'), findsOneWidget);
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'fix_reapply')),
        findsOneWidget,
      );
    });
  });
}
