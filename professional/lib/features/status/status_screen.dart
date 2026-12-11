import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Live Professional Application Status Screen (D5).
/// Automatically switches cards the moment Admin approves/rejects/suspends.
class StatusScreen extends ConsumerWidget {
  const StatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AsyncValue<Professional?> proAsync =
        ref.watch(currentProfessionalProvider);
    final int unreadCount = (ref.watch(proNotificationsProvider).valueOrNull ??
            const <AppNotification>[])
        .where((AppNotification n) => !n.read)
        .length;

    return Scaffold(
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'nav_status'),
        leading: Padding(
          padding: const EdgeInsets.all(10),
          child: Image.asset('assets/images/homigo_logo.png'),
        ),
        actions: <Widget>[
          Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              IconButton(
                tooltip: HomigoStrings.tr(lang, 'notifications'),
                onPressed: () => context.push('/notifications'),
                icon: const Icon(LucideIcons.bell, size: 22),
              ),
              if (unreadCount > 0)
                PositionedDirectional(
                  end: 10,
                  top: 10,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: HomigoColors.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: Center(
              child: HomigoLanguageToggle(
                current: lang,
                onChanged: (LanguageCode next) =>
                    ref.read(languageProvider.notifier).setLanguage(next),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          if (isOffline) HomigoOfflineBanner(lang: lang),
          Expanded(
            child: proAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(HomigoSpacing.screenGutter),
                child: HomigoListSkeleton(count: 2),
              ),
              error: (Object err, _) => HomigoErrorState(
                message: err.toString(),
                retryLabel: HomigoStrings.tr(lang, 'retry'),
                onRetry: () => ref.invalidate(currentProfessionalProvider),
              ),
              data: (Professional? pro) {
                if (pro == null) {
                  return HomigoEmptyState(
                    icon: LucideIcons.userPlus,
                    message: HomigoStrings.tr(lang, 'locked_nav_desc'),
                    actionLabel: HomigoStrings.tr(lang, 'next'),
                    onAction: () => context.go('/register'),
                  );
                }

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    HomigoSpacing.screenGutter,
                    HomigoSpacing.screenGutter,
                    HomigoSpacing.screenGutter,
                    108,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      _StatusBannerCard(
                        pro: pro,
                        lang: lang,
                        onReapply: () {
                          ref.read(isEditModeReapplyProvider.notifier).state =
                              true;
                          context.go('/register');
                        },
                        onSetAvailability: () => context.go('/availability'),
                        onGoDashboard: () => context.go('/dashboard'),
                        onLogout: () async {
                          await ref
                              .read(professionalRepositoryProvider)
                              .setOnlinePresence(pro.id, false);
                          await FirebaseAuth.instance.signOut();
                          if (context.mounted) context.go('/login');
                        },
                      ),
                      const SizedBox(height: 16),
                      HomigoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(14),
                                  child: pro.photoUrl.isNotEmpty
                                      ? Image.network(
                                          pro.photoUrl,
                                          width: 64,
                                          height: 64,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              _avatarFallback(),
                                        )
                                      : _avatarFallback(),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        pro.fullName,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium,
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${pro.specialty} · ${pro.city}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium,
                                      ),
                                    ],
                                  ),
                                ),
                                HomigoStatusPill(
                                  status: pro.status.value,
                                  lang: lang,
                                ),
                              ],
                            ),
                            if (pro.isDemo) ...<Widget>[
                              const SizedBox(height: 12),
                              HomigoDemoRibbon(
                                label: HomigoStrings.tr(lang, 'demo_badge'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _avatarFallback() => Container(
        width: 64,
        height: 64,
        color: HomigoColors.tealTint,
        child: const Icon(
          LucideIcons.userRound,
          size: 28,
          color: HomigoColors.primary,
        ),
      );
}

class _StatusBannerCard extends StatefulWidget {
  const _StatusBannerCard({
    required this.pro,
    required this.lang,
    required this.onReapply,
    required this.onSetAvailability,
    required this.onGoDashboard,
    required this.onLogout,
  });

  final Professional pro;
  final LanguageCode lang;
  final VoidCallback onReapply;
  final VoidCallback onSetAvailability;
  final VoidCallback onGoDashboard;
  final VoidCallback onLogout;

  @override
  State<_StatusBannerCard> createState() => _StatusBannerCardState();
}

class _StatusBannerCardState extends State<_StatusBannerCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ProfessionalStatus status = widget.pro.status;
    final LanguageCode lang = widget.lang;

    if (status == ProfessionalStatus.approved) {
      return HomigoCard(
        color: HomigoColors.successTint,
        borderColor: HomigoColors.success.withValues(alpha: 0.35),
        padding: const EdgeInsets.all(20),
        child: Column(
          children: <Widget>[
            const HomigoSuccessCheckmark(size: 76),
            const SizedBox(height: 14),
            Text(
              HomigoStrings.tr(lang, 'you_are_live'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: HomigoColors.ink,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              HomigoStrings.tr(lang, 'you_are_live_desc'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 18),
            HomigoPrimaryButton(
              label: HomigoStrings.tr(lang, 'set_availability'),
              icon: LucideIcons.calendarClock,
              onPressed: widget.onSetAvailability,
            ),
            const SizedBox(height: 10),
            HomigoSecondaryButton(
              label: HomigoStrings.tr(lang, 'go_to_dashboard'),
              onPressed: widget.onGoDashboard,
            ),
          ],
        ),
      );
    }

    if (status == ProfessionalStatus.rejected) {
      return HomigoCard(
        color: HomigoColors.errorTint,
        borderColor: HomigoColors.error.withValues(alpha: 0.35),
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Center(
              child: Icon(
                LucideIcons.circleX,
                size: 46,
                color: HomigoColors.error,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              HomigoStrings.tr(lang, 'rejected_title'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.pro.rejectionReason != null &&
                widget.pro.rejectionReason!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: HomigoColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: HomigoColors.error.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  widget.pro.rejectionReason!,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: HomigoColors.error,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            HomigoPrimaryButton(
              label: HomigoStrings.tr(lang, 'fix_reapply'),
              icon: LucideIcons.pencil,
              onPressed: widget.onReapply,
            ),
          ],
        ),
      );
    }

    if (status == ProfessionalStatus.suspended ||
        status == ProfessionalStatus.deleted) {
      return HomigoCard(
        color: HomigoColors.bg,
        borderColor: HomigoColors.line,
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Center(
              child: Icon(
                LucideIcons.ban,
                size: 46,
                color: HomigoColors.slate,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              HomigoStrings.tr(lang, 'suspended_title'),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (widget.pro.suspendReason != null &&
                widget.pro.suspendReason!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                widget.pro.suspendReason!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
            const SizedBox(height: 18),
            HomigoSecondaryButton(
              label: HomigoStrings.tr(lang, 'logout'),
              icon: LucideIcons.logOut,
              onPressed: widget.onLogout,
            ),
          ],
        ),
      );
    }

    // PENDING (amber, subtle shimmer without hourglass icon, §9 D5)
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (BuildContext context, Widget? child) {
        final Color bg = Color.lerp(
          HomigoColors.warningTint,
          HomigoColors.warningTint.withValues(alpha: 0.55),
          _pulseCtrl.value,
        )!;
        return HomigoCard(
          color: bg,
          borderColor: HomigoColors.warning.withValues(alpha: 0.4),
          padding: const EdgeInsets.all(20),
          child: child!,
        );
      },
      child: Column(
        children: <Widget>[
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: HomigoColors.surface,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.shieldCheck,
              size: 28,
              color: HomigoColors.warning,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            HomigoStrings.tr(lang, 'under_review'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            HomigoStrings.tr(lang, 'under_review_desc'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

/// Explanatory locked view if an unapproved pro tries to access Appointments or Availability (§9).
class LockedFeatureScreen extends ConsumerWidget {
  const LockedFeatureScreen({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    return Scaffold(
      appBar: HomigoAppBar(title: title),
      body: HomigoEmptyState(
        icon: LucideIcons.lock,
        message:
            '${HomigoStrings.tr(lang, 'locked_nav_title')}\n${HomigoStrings.tr(lang, 'locked_nav_desc')}',
        actionLabel: HomigoStrings.tr(lang, 'nav_status'),
        onAction: () => context.go('/status'),
      ),
    );
  }
}
