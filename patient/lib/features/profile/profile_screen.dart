import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';
import '../../core/widgets/patient_avatar.dart';
import '../emergency/emergency_sheet.dart';
import 'profile_setup_screen.dart';

/// Patient Profile & Settings (P12): edit profile, family members, EN/UR, FAQ,
/// Terms/Privacy, Emergency Info, Delete Account, and Logout.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  void _showInfoDialog(
    BuildContext context, {
    required String title,
    required String body,
    required LanguageCode lang,
  }) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(HomigoStrings.tr(lang, 'close')),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
    String uid,
    LanguageCode lang,
  ) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(HomigoStrings.tr(lang, 'delete_account_title')),
        content: Text(HomigoStrings.tr(lang, 'delete_account_body')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(HomigoStrings.tr(lang, 'close')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              HomigoStrings.tr(lang, 'delete_account'),
              style: const TextStyle(color: HomigoColors.error),
            ),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(patientRepositoryProvider).softDeleteAccount(uid);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    final Patient? patient = ref.watch(currentPatientProvider).valueOrNull;
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'nav_profile'),
      ),
      body: patient == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
              children: <Widget>[
                if (offline) ...<Widget>[
                  HomigoOfflineBanner(lang: lang),
                  const SizedBox(height: 12),
                ],
                HomigoHeroCard(
                  child: Row(
                    children: <Widget>[
                      PatientAvatarWidget(
                        avatarUrl: patient.avatarUrl,
                        avatarStyle: patient.avatarStyle,
                        size: 68,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              patient.fullName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(color: Colors.white),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${PhoneUtils.formatDisplay03xx(patient.phone)} · ${patient.city}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.88),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: HomigoStrings.tr(lang, 'edit_profile'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  const ProfileSetupScreen(isEditing: true),
                            ),
                          );
                        },
                        icon: const Icon(
                          LucideIcons.pencil,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                HomigoCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        leading: const Icon(LucideIcons.users,
                            color: HomigoColors.primary),
                        title: Text(
                            HomigoStrings.tr(lang, 'family_members_title')),
                        trailing: Icon(lang == LanguageCode.ur
                            ? LucideIcons.arrowLeft
                            : LucideIcons.chevronRight),
                        onTap: () => context.push('/family'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(LucideIcons.messageSquare,
                            color: HomigoColors.primary),
                        title: Text(HomigoStrings.tr(lang, 'nav_chat')),
                        trailing: Icon(lang == LanguageCode.ur
                            ? LucideIcons.arrowLeft
                            : LucideIcons.chevronRight),
                        onTap: () => context.push('/chat'),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(LucideIcons.globe,
                            color: HomigoColors.primary),
                        title: Text(HomigoStrings.tr(lang, 'language')),
                        trailing: HomigoLanguageToggle(
                          current: lang,
                          onChanged: (LanguageCode next) => ref
                              .read(languageProvider.notifier)
                              .setLanguage(next),
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(LucideIcons.triangleAlert,
                            color: HomigoColors.error),
                        title: Text(
                            HomigoStrings.tr(lang, 'emergency_banner_btn')),
                        trailing: Icon(lang == LanguageCode.ur
                            ? LucideIcons.arrowLeft
                            : LucideIcons.chevronRight),
                        onTap: () => showEmergencySheet(
                          context,
                          lang: lang,
                          emergencyNumber: settings.emergencyNumber,
                          emergencyContact: patient.emergencyContact,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                HomigoCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        leading: const Icon(LucideIcons.circleHelp,
                            color: HomigoColors.primary),
                        title: Text(HomigoStrings.tr(lang, 'help_faq')),
                        onTap: () => _showInfoDialog(
                          context,
                          title: HomigoStrings.tr(lang, 'help_faq'),
                          body:
                              '${HomigoStrings.tr(lang, 'faq_q2')}\n${HomigoStrings.tr(lang, 'faq_a2')}\n\n${HomigoStrings.tr(lang, 'faq_q3')}\n${HomigoStrings.tr(lang, 'faq_a3')}',
                          lang: lang,
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(LucideIcons.info,
                            color: HomigoColors.primary),
                        title:
                            Text(HomigoStrings.tr(lang, 'about_disclaimer')),
                        onTap: () => _showInfoDialog(
                          context,
                          title: HomigoStrings.tr(lang, 'about_disclaimer'),
                          body: settings.disclaimer.resolve(lang),
                          lang: lang,
                        ),
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(LucideIcons.shieldCheck,
                            color: HomigoColors.primary),
                        title: Text(HomigoStrings.tr(lang, 'terms_privacy')),
                        onTap: () => _showInfoDialog(
                          context,
                          title: HomigoStrings.tr(lang, 'terms_privacy'),
                          body:
                              '${HomigoStrings.tr(lang, 'consent_terms_body')}\n\n${HomigoStrings.tr(lang, 'consent_privacy_body')}',
                          lang: lang,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                HomigoSecondaryButton(
                  label: HomigoStrings.tr(lang, 'logout'),
                  icon: LucideIcons.logOut,
                  onPressed: () => FirebaseAuth.instance.signOut(),
                ),
                const SizedBox(height: 10),
                HomigoDestructiveButton(
                  label: HomigoStrings.tr(lang, 'delete_account'),
                  icon: LucideIcons.trash2,
                  fullWidth: true,
                  onPressed: offline
                      ? null
                      : () => _confirmDeleteAccount(
                          context, ref, patient.id, lang),
                ),
                const SizedBox(height: 18),
                HomigoDisclaimerBanner(
                  text: settings.disclaimer.resolve(lang),
                ),
              ],
            ),
    );
  }
}
