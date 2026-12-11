import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Mandatory first-time unticked Consent Screen ([ADD-03] & P2).
class ConsentScreen extends ConsumerStatefulWidget {
  const ConsentScreen({super.key});

  @override
  ConsumerState<ConsentScreen> createState() => _ConsentScreenState();
}

class _ConsentScreenState extends ConsumerState<ConsentScreen> {
  bool _termsAccepted = false;
  bool _privacyAccepted = false;
  bool _saving = false;
  String? _error;

  void _openNoticeDialog({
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

  Future<void> _submit() async {
    final LanguageCode lang = ref.read(languageProvider);
    if (!_termsAccepted || !_privacyAccepted) {
      setState(() => _error = HomigoStrings.tr(lang, 'consent_required'));
      return;
    }

    final user = ref.read(authUserProvider).valueOrNull;
    if (user == null) return;

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await ref.read(patientRepositoryProvider).saveConsents(
            user.uid,
            PatientConsents(
              terms: true,
              privacy: true,
              at: DateTime.now().toUtc().toIso8601String(),
            ),
          );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = ErrorMapper.localize(e, lang));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      appBar: HomigoAppBar(
        title: HomigoStrings.tr(lang, 'consent_title'),
        actions: <Widget>[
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
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (offline) ...<Widget>[
                HomigoOfflineBanner(lang: lang),
                const SizedBox(height: 12),
              ],
              HomigoCard(
                color: HomigoColors.tealTint,
                child: Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.shieldCheck,
                      size: 28,
                      color: HomigoColors.primary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        HomigoStrings.tr(lang, 'consent_subtitle'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: HomigoColors.ink,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _ConsentCheckboxCard(
                checked: _termsAccepted,
                label: HomigoStrings.tr(lang, 'consent_terms_label'),
                readLabel: HomigoStrings.tr(lang, 'consent_read_full'),
                onChanged: (bool v) => setState(() {
                  _termsAccepted = v;
                  _error = null;
                }),
                onReadMore: () => _openNoticeDialog(
                  title: HomigoStrings.tr(lang, 'terms_privacy'),
                  body: HomigoStrings.tr(lang, 'consent_terms_body'),
                  lang: lang,
                ),
              ),
              const SizedBox(height: 12),
              _ConsentCheckboxCard(
                checked: _privacyAccepted,
                label: HomigoStrings.tr(lang, 'consent_privacy_label'),
                readLabel: HomigoStrings.tr(lang, 'consent_read_full'),
                onChanged: (bool v) => setState(() {
                  _privacyAccepted = v;
                  _error = null;
                }),
                onReadMore: () => _openNoticeDialog(
                  title: HomigoStrings.tr(lang, 'consent_title'),
                  body: HomigoStrings.tr(lang, 'consent_privacy_body'),
                  lang: lang,
                ),
              ),
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    const Icon(
                      LucideIcons.circleAlert,
                      size: 16,
                      color: HomigoColors.error,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: HomigoColors.error,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              HomigoPrimaryButton(
                label: HomigoStrings.tr(lang, 'consent_continue'),
                loading: _saving,
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConsentCheckboxCard extends StatelessWidget {
  const _ConsentCheckboxCard({
    required this.checked,
    required this.label,
    required this.readLabel,
    required this.onChanged,
    required this.onReadMore,
  });

  final bool checked;
  final String label;
  final String readLabel;
  final ValueChanged<bool> onChanged;
  final VoidCallback onReadMore;

  @override
  Widget build(BuildContext context) {
    return HomigoCard(
      borderColor: checked ? HomigoColors.primary : HomigoColors.line,
      onTap: () => onChanged(!checked),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Checkbox(
                value: checked,
                onChanged: (bool? v) => onChanged(v == true),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onReadMore,
              child: Text(readLabel),
            ),
          ),
        ],
      ),
    );
  }
}
