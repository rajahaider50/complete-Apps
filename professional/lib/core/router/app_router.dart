import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../features/appointments/appointments_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/auth/splash_screen.dart';
import '../../features/availability/availability_screen.dart';
import '../../features/dashboard/dashboard_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/registration/registration_wizard_screen.dart';
import '../../features/status/status_screen.dart';
import '../providers/app_providers.dart';

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  return GoRouter(
    initialLocation: '/splash',
    routes: <RouteBase>[
      GoRoute(
        path: '/splash',
        builder: (_, __) => const SplashScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (_, __) => const RegistrationWizardScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (_, __) => const NotificationsScreen(),
      ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) {
          return _ProfessionalShell(
            location: state.uri.path,
            child: child,
          );
        },
        routes: <RouteBase>[
          GoRoute(
            path: '/status',
            builder: (_, __) => const StatusScreen(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (BuildContext context, GoRouterState state) {
              return const _ApprovedGate(
                fallback: StatusScreen(),
                child: DashboardScreen(),
              );
            },
          ),
          GoRoute(
            path: '/appointments',
            builder: (BuildContext context, GoRouterState state) {
              return _ApprovedGate(
                fallbackBuilder: (LanguageCode lang) => LockedFeatureScreen(
                  title: HomigoStrings.tr(lang, 'nav_appointments'),
                ),
                child: const AppointmentsScreen(),
              );
            },
          ),
          GoRoute(
            path: '/availability',
            builder: (BuildContext context, GoRouterState state) {
              return _ApprovedGate(
                fallbackBuilder: (LanguageCode lang) => LockedFeatureScreen(
                  title: HomigoStrings.tr(lang, 'nav_availability'),
                ),
                child: const AvailabilityScreen(),
              );
            },
          ),
          GoRoute(
            path: '/profile',
            builder: (_, __) => const ProfileScreen(),
          ),
        ],
      ),
    ],
  );
});

class _ApprovedGate extends ConsumerWidget {
  const _ApprovedGate({
    required this.child,
    this.fallback,
    this.fallbackBuilder,
  });

  final Widget child;
  final Widget? fallback;
  final Widget Function(LanguageCode lang)? fallbackBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Professional? pro =
        ref.watch(currentProfessionalProvider).valueOrNull;
    if (pro?.status == ProfessionalStatus.approved) {
      return child;
    }
    if (fallbackBuilder != null) {
      return fallbackBuilder!(lang);
    }
    return fallback ?? const StatusScreen();
  }
}

class _ProfessionalShell extends ConsumerWidget {
  const _ProfessionalShell({
    required this.location,
    required this.child,
  });

  final String location;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Professional? pro =
        ref.watch(currentProfessionalProvider).valueOrNull;
    final bool isApproved = pro?.status == ProfessionalStatus.approved;
    final int pendingCount = (ref.watch(proAppointmentsProvider).valueOrNull ??
            const <Appointment>[])
        .where((Appointment a) => a.status == AppointmentStatus.pending)
        .length;

    final List<({String route, HomigoNavDestination dest})> items = isApproved
        ? <({String route, HomigoNavDestination dest})>[
            (
              route: '/dashboard',
              dest: HomigoNavDestination(
                icon: LucideIcons.layoutDashboard,
                label: HomigoStrings.tr(lang, 'nav_dashboard'),
              ),
            ),
            (
              route: '/appointments',
              dest: HomigoNavDestination(
                icon: LucideIcons.calendarCheck,
                label: HomigoStrings.tr(lang, 'nav_appointments'),
                badgeCount: pendingCount,
              ),
            ),
            (
              route: '/availability',
              dest: HomigoNavDestination(
                icon: LucideIcons.calendarClock,
                label: HomigoStrings.tr(lang, 'nav_availability'),
              ),
            ),
            (
              route: '/profile',
              dest: HomigoNavDestination(
                icon: LucideIcons.userRound,
                label: HomigoStrings.tr(lang, 'nav_profile'),
              ),
            ),
          ]
        : <({String route, HomigoNavDestination dest})>[
            (
              route: '/status',
              dest: HomigoNavDestination(
                icon: LucideIcons.shieldCheck,
                label: HomigoStrings.tr(lang, 'nav_status'),
              ),
            ),
            (
              route: '/profile',
              dest: HomigoNavDestination(
                icon: LucideIcons.userRound,
                label: HomigoStrings.tr(lang, 'nav_profile'),
              ),
            ),
          ];

    int currentIndex = items.indexWhere((item) => location.startsWith(item.route));
    if (currentIndex < 0) currentIndex = 0;

    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: HomigoGlassBottomNav(
        destinations: items.map((item) => item.dest).toList(),
        currentIndex: currentIndex,
        onTap: (int idx) {
          final String target = items[idx].route;
          if (location != target) {
            context.go(target);
          }
        },
      ),
    );
  }
}
