import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/appointments/appointment_detail_screen.dart';
import '../../features/appointments/appointments_screen.dart';
import '../../features/auth/consent_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/onboarding_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/booking/booking_wizard_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/professionals/professional_detail_screen.dart';
import '../../features/professionals/professionals_list_screen.dart';
import '../../features/profile/family_members_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/profile/profile_setup_screen.dart';
import '../providers/app_providers.dart';

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final ValueNotifier<int> refreshSignal = ValueNotifier<int>(0);
  ref.listen<AsyncValue<User?>>(
      authUserProvider, (_, __) => refreshSignal.value++);
  ref.listen<AsyncValue<Patient?>>(
      currentPatientProvider, (_, __) => refreshSignal.value++);
  ref.listen<bool>(seenOnboardingProvider, (_, __) => refreshSignal.value++);

  return GoRouter(
    initialLocation: '/splash',
    refreshListenable: refreshSignal,
    redirect: (BuildContext context, GoRouterState state) {
      final String loc = state.matchedLocation;
      final AsyncValue<User?> userAsync = ref.read(authUserProvider);
      if (userAsync.isLoading) return loc == '/splash' ? null : '/splash';

      final User? user = userAsync.valueOrNull;
      final bool seenOnboarding = ref.read(seenOnboardingProvider);

      if (user == null) {
        if (!seenOnboarding) {
          return loc == '/onboarding' ? null : '/onboarding';
        }
        return (loc == '/login' || loc == '/onboarding') ? null : '/login';
      }

      final AsyncValue<Patient?> patientAsync = ref.read(currentPatientProvider);
      if (patientAsync.isLoading) {
        return loc == '/splash' ? null : '/splash';
      }

      final Patient? patient = patientAsync.valueOrNull;
      if (patient == null) {
        return loc == '/consent' ? null : '/consent';
      }

      if (patient.status == PatientStatus.suspended ||
          patient.status == PatientStatus.deleted) {
        FirebaseAuth.instance.signOut();
        return '/login';
      }

      final bool hasConsents = patient.consents != null &&
          patient.consents!.terms &&
          patient.consents!.privacy;
      if (!hasConsents) {
        return loc == '/consent' ? null : '/consent';
      }

      final bool hasProfile =
          patient.fullName.trim().isNotEmpty && patient.age > 0;
      if (!hasProfile) {
        return loc == '/profile-setup' ? null : '/profile-setup';
      }

      if (loc == '/splash' ||
          loc == '/onboarding' ||
          loc == '/login' ||
          loc == '/consent' ||
          loc == '/profile-setup') {
        return '/home';
      }
      return null;
    },
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (_, __) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/consent',
        builder: (_, __) => const ConsentScreen(),
      ),
      GoRoute(
        path: '/profile-setup',
        builder: (_, __) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: '/pro/:id',
        builder: (BuildContext context, GoRouterState state) {
          return ProfessionalDetailScreen(
            professionalId: state.pathParameters['id'] ?? '',
          );
        },
      ),
      GoRoute(
        path: '/book/:id',
        builder: (BuildContext context, GoRouterState state) {
          final Appointment? rescheduleFrom = state.extra is Appointment
              ? state.extra as Appointment
              : null;
          return BookingWizardScreen(
            professionalId: state.pathParameters['id'] ?? '',
            rescheduleAppointment: rescheduleFrom,
          );
        },
      ),
      GoRoute(
        path: '/appointment/:id',
        builder: (BuildContext context, GoRouterState state) {
          return AppointmentDetailScreen(
            appointmentId: state.pathParameters['id'] ?? '',
          );
        },
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/chat',
        builder: (_, __) => const ChatScreen(),
      ),
      GoRoute(
        path: '/family',
        builder: (_, __) => const FamilyMembersScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (BuildContext context, GoRouterState state,
            StatefulNavigationShell navigationShell) {
          return _PatientShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/home',
                builder: (_, __) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/professionals',
                builder: (_, __) => const ProfessionalsListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/appointments',
                builder: (_, __) => const AppointmentsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/profile',
                builder: (_, __) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _PatientShell extends ConsumerWidget {
  const _PatientShell({required this.navigationShell});
  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final List<Appointment> appointments =
        ref.watch(patientAppointmentsProvider).valueOrNull ??
            const <Appointment>[];
    final int activeUpcoming = appointments
        .where((Appointment a) =>
            a.status == AppointmentStatus.pending ||
            a.status == AppointmentStatus.confirmed)
        .length;

    return Scaffold(
      extendBody: true,
      body: navigationShell,
      bottomNavigationBar: HomigoGlassBottomNav(
        currentIndex: navigationShell.currentIndex,
        onTap: (int idx) {
          navigationShell.goBranch(
            idx,
            initialLocation: idx == navigationShell.currentIndex,
          );
        },
        destinations: <HomigoNavDestination>[
          HomigoNavDestination(
            icon: LucideIcons.house,
            label: HomigoStrings.tr(lang, 'nav_home'),
          ),
          HomigoNavDestination(
            icon: LucideIcons.stethoscope,
            label: HomigoStrings.tr(lang, 'nav_professionals'),
          ),
          HomigoNavDestination(
            icon: LucideIcons.calendarCheck,
            label: HomigoStrings.tr(lang, 'nav_appointments'),
            badgeCount: activeUpcoming,
          ),
          HomigoNavDestination(
            icon: LucideIcons.user,
            label: HomigoStrings.tr(lang, 'nav_profile'),
          ),
        ],
      ),
    );
  }
}
