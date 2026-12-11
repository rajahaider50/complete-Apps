import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Professional Phone + WhatsApp OTP Login Screen (D1).
/// Enforces role-bound `role: 'professional'` custom token verification.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final GlobalKey<HomigoOtpFieldState> _otpKey = GlobalKey<HomigoOtpFieldState>();

  bool _otpStep = false;
  bool _sendingOtp = false;
  bool _verifying = false;
  bool _otpErrorState = false;
  bool _otpSuccessState = false;
  bool _demoHintActive = true;
  int _resendSeconds = 0;
  String _otpCode = '';
  String? _errorMessage;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    final LanguageCode lang = ref.read(languageProvider);
    if (ref.read(isOfflineProvider).valueOrNull == true) {
      setState(() => _errorMessage = HomigoStrings.tr(lang, 'offline_action_disabled'));
      return;
    }

    final String? normalized = PhoneUtils.normalizePkPhone(_phoneController.text);
    if (normalized == null) {
      setState(() => _errorMessage = HomigoStrings.tr(lang, 'phone_invalid'));
      return;
    }

    setState(() {
      _sendingOtp = true;
      _errorMessage = null;
      _otpErrorState = false;
    });

    try {
      final OtpSendResult res = await ref.read(apiClientProvider).sendOtp(
            phone: normalized,
            role: 'professional',
          );
      if (!mounted) return;
      setState(() {
        _otpStep = true;
        _demoHintActive = res.demo;
      });
      _startResendCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = ErrorMapper.localize(e, lang));
    } finally {
      if (mounted) setState(() => _sendingOtp = false);
    }
  }

  Future<void> _verifyOtp([String? submittedCode]) async {
    final LanguageCode lang = ref.read(languageProvider);
    final String code = (submittedCode ?? _otpCode).trim();
    if (code.length != 6) {
      setState(() {
        _otpErrorState = true;
        _errorMessage = HomigoStrings.tr(lang, 'otp_invalid');
      });
      return;
    }

    final String? normalized = PhoneUtils.normalizePkPhone(_phoneController.text);
    if (normalized == null) return;

    setState(() {
      _verifying = true;
      _errorMessage = null;
      _otpErrorState = false;
    });

    try {
      final OtpVerifyResult res = await ref.read(apiClientProvider).verifyOtp(
            phone: normalized,
            code: code,
            role: 'professional',
          );

      // Role check: patient token must never open the Professional workspace (§4.1)
      if (res.role != 'professional') {
        throw ApiException(
          code: 'ROLE_MISMATCH',
          message: 'Account role mismatch.',
        );
      }

      setState(() => _otpSuccessState = true);
      await FirebaseAuth.instance.signInWithCustomToken(res.customToken);
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted) return;

      // Double check live profile status
      final DocumentSnapshot<Map<String, dynamic>> snap = await FirebaseFirestore
          .instance
          .collection('professionals')
          .doc(res.uid)
          .get();

      if (!mounted) return;
      final String status =
          (snap.data()?['status'] as String?) ?? res.status;
      final String fullName = (snap.data()?['fullName'] as String?) ?? '';

      if (res.isNewUser || status == 'DRAFT' || fullName.trim().isEmpty) {
        context.go('/register');
      } else if (status == 'APPROVED') {
        context.go('/dashboard');
      } else {
        context.go('/status');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _otpSuccessState = false;
        _otpErrorState = true;
        _errorMessage = ErrorMapper.localize(e, lang);
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _selectDemoNumber(String formatted) {
    setState(() {
      _phoneController.text = formatted;
      _errorMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isOffline = ref.watch(isOfflineProvider).valueOrNull ?? false;
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (isOffline) HomigoOfflineBanner(lang: lang),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(HomigoSpacing.screenGutter),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        HomigoDemoRibbon(
                          label:
                              '${HomigoStrings.tr(lang, 'demo_badge')} · ${HomigoStrings.tr(lang, 'app_title_pro')}',
                        ),
                        HomigoLanguageToggle(
                          current: lang,
                          onChanged: (LanguageCode next) => ref
                              .read(languageProvider.notifier)
                              .setLanguage(next),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: HomigoColors.surface,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: HomigoSpacing.shadowSm,
                        ),
                        child: Image.asset(
                          'assets/images/homigo_logo_stacked.png',
                          width: 112,
                          height: 112,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      HomigoStrings.tr(lang, 'tagline'),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: HomigoColors.primary,
                          ),
                    ),
                    const SizedBox(height: 24),
                    HomigoCard(
                      padding: const EdgeInsets.all(20),
                      child: AnimatedSwitcher(
                        duration: HomigoMotion.base,
                        child: !_otpStep
                            ? _buildPhoneForm(lang, settings, isOffline)
                            : _buildOtpForm(lang, settings, isOffline),
                      ),
                    ),
                    const SizedBox(height: 18),
                    HomigoDisclaimerBanner(
                      text: settings.disclaimer.resolve(lang),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoneForm(
    LanguageCode lang,
    AppSettings settings,
    bool isOffline,
  ) {
    return Column(
      key: const ValueKey<String>('phone_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        HomigoPhoneField(
          label: HomigoStrings.tr(lang, 'phone_label'),
          controller: _phoneController,
          hint: HomigoStrings.tr(lang, 'phone_hint'),
          errorText: _errorMessage,
          onChanged: (_) {
            if (_errorMessage != null) {
              setState(() => _errorMessage = null);
            }
          },
        ),
        const SizedBox(height: 14),
        if (settings.demoMode) ...<Widget>[
          Text(
            HomigoStrings.tr(lang, 'demo_account_hint'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              HomigoFilterChip(
                label: '0301-7654321 (Approved)',
                selected: _phoneController.text == '0301-7654321',
                onTap: () => _selectDemoNumber('0301-7654321'),
              ),
              HomigoFilterChip(
                label: '0302-1112223 (Pending)',
                selected: _phoneController.text == '0302-1112223',
                onTap: () => _selectDemoNumber('0302-1112223'),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],
        HomigoPrimaryButton(
          label: HomigoStrings.tr(lang, 'send_otp'),
          icon: LucideIcons.messageCircle,
          loading: _sendingOtp,
          onPressed: isOffline ? null : _sendOtp,
        ),
      ],
    );
  }

  Widget _buildOtpForm(
    LanguageCode lang,
    AppSettings settings,
    bool isOffline,
  ) {
    return Column(
      key: const ValueKey<String>('otp_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          HomigoStrings.tr(lang, 'otp_title'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: <Widget>[
            Text(
              HomigoStrings.tr(lang, 'otp_subtitle'),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                PhoneUtils.normalizePkPhone(_phoneController.text) ??
                    _phoneController.text,
                style: HomigoTypography.tabular.copyWith(
                  fontWeight: FontWeight.w700,
                  color: HomigoColors.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (_demoHintActive || settings.demoMode) ...<Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: HomigoColors.tealTint,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: HomigoColors.primary.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  LucideIcons.sparkles,
                  size: 18,
                  color: HomigoColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    HomigoStrings.tr(lang, 'demo_otp_box'),
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: HomigoColors.primary,
                        ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _otpKey.currentState?.setCode('123456');
                  },
                  child: Text(HomigoStrings.tr(lang, 'verify')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        HomigoOtpField(
          key: _otpKey,
          hasError: _otpErrorState,
          isSuccess: _otpSuccessState,
          onChanged: (String code) {
            setState(() {
              _otpCode = code;
              _otpErrorState = false;
              _errorMessage = null;
            });
          },
          onCompleted: (String code) => _verifyOtp(code),
        ),
        if (_errorMessage != null) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Icon(
                LucideIcons.circleAlert,
                size: 16,
                color: HomigoColors.error,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _errorMessage!,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: HomigoColors.error),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 18),
        HomigoPrimaryButton(
          label: HomigoStrings.tr(lang, 'verify'),
          icon: LucideIcons.shieldCheck,
          loading: _verifying,
          onPressed: isOffline ? null : () => _verifyOtp(),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            TextButton.icon(
              onPressed: _verifying
                  ? null
                  : () {
                      setState(() {
                        _otpStep = false;
                        _otpErrorState = false;
                        _errorMessage = null;
                      });
                    },
              icon: const Icon(LucideIcons.pencil, size: 16),
              label: Text(HomigoStrings.tr(lang, 'change_number')),
            ),
            TextButton(
              onPressed: _resendSeconds > 0 || _sendingOtp || isOffline
                  ? null
                  : _sendOtp,
              child: Text(
                _resendSeconds > 0
                    ? '${HomigoStrings.tr(lang, 'resend_in')} ${_resendSeconds}s'
                    : HomigoStrings.tr(lang, 'resend_otp'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
