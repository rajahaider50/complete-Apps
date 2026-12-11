import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:homigo_patient/core/providers/app_providers.dart';
import 'package:homigo_patient/features/auth/consent_screen.dart';
import 'package:homigo_patient/features/auth/login_screen.dart';
import 'package:homigo_patient/features/auth/onboarding_screen.dart';
import 'package:homigo_patient/features/booking/booking_wizard_screen.dart';
import 'package:homigo_patient/features/emergency/emergency_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BookingRules & SlotUtils', () {
    test('red-flag emergency blocks booking progression ([ADD-02])', () {
      expect(
        BookingRules.canProceedFromDetails(
          forWhom: ForWhom.self,
          familyName: '',
          isEmergencyRedFlag: true,
        ),
        isFalse,
      );
      expect(
        BookingRules.canProceedFromDetails(
          forWhom: ForWhom.self,
          familyName: '',
          isEmergencyRedFlag: false,
        ),
        isTrue,
      );
      expect(
        BookingRules.canProceedFromDetails(
          forWhom: ForWhom.family,
          familyName: 'A',
          isEmergencyRedFlag: false,
        ),
        isFalse,
      );
      expect(
        BookingRules.canProceedFromDetails(
          forWhom: ForWhom.family,
          familyName: 'Amna Bibi',
          isEmergencyRedFlag: false,
        ),
        isTrue,
      );
    });

    test('excludes locked & past slots and rounds aggregate rating (P7/P10)', () {
      const AvailabilitySchedule schedule = AvailabilitySchedule(
        days: <int>[1, 2, 3, 4, 5],
        startTime: '09:00',
        endTime: '12:00',
        slotMinutes: 60,
        offDates: <String>['2026-12-25'],
      );

      final List<String> open = SlotUtils.availableSlotsForDate(
        schedule: schedule,
        dateYmd: '2026-12-14', // Monday
        weekdayIso: 1,
        lockedSlotTimes: const <String>{'10:00'},
        nowKarachi: DateTime(2026, 12, 14, 9, 10),
      );
      expect(open, equals(const <String>['11:00']));

      // Off-date yields empty
      final List<String> offDay = SlotUtils.availableSlotsForDate(
        schedule: schedule,
        dateYmd: '2026-12-25',
        weekdayIso: 5,
        nowKarachi: DateTime(2026, 12, 14, 8, 0),
      );
      expect(offDay, isEmpty);

      // Aggregate average rating rounding §6.3
      expect(SlotUtils.nextAverageRating(4.5, 2, 5), equals(4.7));
      expect(SlotUtils.nextAverageRating(0.0, 0, 4), equals(4.0));
    });
  });

  group('OnboardingScreen (P1)', () {
    testWidgets('renders slide 1 and toggles EN/UR cleanly',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sharedPrefsProvider.overrideWithValue(prefs),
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
                  child: const OnboardingScreen(),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'onboarding_1_title')),
        findsOneWidget,
      );
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'onboarding_skip')),
        findsOneWidget,
      );

      await tester.tap(find.text('UR'));
      await tester.pumpAndSettle();
      expect(
        find.text(HomigoStrings.tr(LanguageCode.ur, 'onboarding_1_title')),
        findsOneWidget,
      );
    });
  });

  group('LoginScreen (P2)', () {
    testWidgets('validates Pakistan phone number and toggles EN/UR',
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
      await tester.tap(find.text(HomigoStrings.tr(LanguageCode.en, 'send_otp')));
      await tester.pump();
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'phone_invalid')),
        findsOneWidget,
      );

      await tester.tap(find.text('UR'));
      await tester.pumpAndSettle();
      expect(
        find.text(HomigoStrings.tr(LanguageCode.ur, 'send_otp')),
        findsOneWidget,
      );
    });
  });

  group('ConsentScreen ([ADD-03])', () {
    testWidgets('starts with both checkboxes unticked and requires both',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final SharedPreferences prefs = await SharedPreferences.getInstance();

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            sharedPrefsProvider.overrideWithValue(prefs),
            isOfflineProvider.overrideWith((_) => Stream<bool>.value(false)),
          ],
          child: MaterialApp(
            theme: HomigoTheme.light(),
            home: const ConsentScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final List<Checkbox> boxes =
          tester.widgetList<Checkbox>(find.byType(Checkbox)).toList();
      expect(boxes.length, equals(2));
      expect(boxes[0].value, isFalse);
      expect(boxes[1].value, isFalse);

      // Tapping Continue while unticked displays consent_required error
      await tester.tap(
        find.text(HomigoStrings.tr(LanguageCode.en, 'consent_continue')),
      );
      await tester.pump();
      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'consent_required')),
        findsOneWidget,
      );
    });
  });

  group('Emergency Sheet ([ADD-01] / P-EMERG)', () {
    testWidgets('shows 1122 call CTA and never claims ambulance dispatch',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: HomigoTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (BuildContext ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => showEmergencySheet(
                    ctx,
                    lang: LanguageCode.en,
                    emergencyNumber: '1122',
                    emergencyContact: const EmergencyContact(
                      name: 'Tariq Mahmood',
                      phone: '+923001112233',
                    ),
                  ),
                  child: const Text('Open Emergency'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Emergency'));
      await tester.pumpAndSettle();

      expect(
        find.text(HomigoStrings.tr(LanguageCode.en, 'emergency_title')),
        findsOneWidget,
      );
      expect(
        find.text('${HomigoStrings.tr(LanguageCode.en, 'call_1122_cta')} (1122)'),
        findsOneWidget,
      );
      expect(find.textContaining('Tariq Mahmood'), findsOneWidget);
      expect(find.textContaining('dispatched'), findsNothing);
    });
  });
}
