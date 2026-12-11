import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// Patient Phone + WhatsApp OTP Login Screen (P2 & §4.4).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _phoneCtrl = TextEditingController();
  final GlobalKey<HomigoOtpFieldState> _otpKey =
      GlobalKey<HomigoOtpFieldState>();

  bool _otpSent = false;
  bool _sending = false;
  bool _verifying = false;
  bool _otpError = false;
  bool _otpSuccess = false;
  bool _showDemoHint = false;
  String? _phoneError;
  String? _otpStatusError;
  String _currentOtp = '';
  int _resendSeconds = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 30);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (Timer t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  Future<void> _sendOtp() async {
    final LanguageCode lang = ref.read(languageProvider);
    final String? canonical = PhoneUtils.normalizePkPhone(_phoneCtrl.text);
    if (canonical == null) {
      setState(() {
        _phoneError = HomigoStrings.tr(lang, 'phone_invalid');
      });
      return;
    }

    setState(() {
      _phoneError = null;
      _otpStatusError = null;
      _sending = true;
    });

    try {
      final OtpSendResponse res = await ref.read(apiClientProvider).sendOtp(
            phone: canonical,
            role: UserRole.patient.value,
          );
      if (!mounted) return;
      setState(() {
        _otpSent = true;
        _otpError = false;
        _otpSuccess = false;
        _showDemoHint = res.demoMode ||
            PhoneUtils.isDemoPhone(
              canonical,
              whitelist: ref.read(appSettingsProvider).valueOrNull?.demoPhones,
            );
      });
      _startCooldown();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _phoneError = ErrorMapper.localize(e, lang);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verifyOtp([String? submittedCode]) async {
    final LanguageCode lang = ref.read(languageProvider);
    final String code = submittedCode ?? _currentOtp;
    if (code.length != 6 || _verifying) return;

    final String? canonical = PhoneUtils.normalizePkPhone(_phoneCtrl.text);
    if (canonical == null) return;

    setState(() {
      _verifying = true;
      _otpError = false;
      _otpStatusError = null;
    });

    try {
      final OtpVerifyResponse res = await ref.read(apiClientProvider).verifyOtp(
            phone: canonical,
            code: code,
            role: UserRole.patient.value,
          );
      setState(() => _otpSuccess = true);
      await FirebaseAuth.instance.signInWithCustomToken(res.customToken);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _otpError = true;
        _otpSuccess = false;
        _otpStatusError = ErrorMapper.localize(e, lang);
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final bool offline = ref.watch(isOfflineProvider).valueOrNull ?? false;

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            if (offline) HomigoOfflineBanner(lang: lang),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Image.asset(
                          'assets/images/homigo_logo_horizontal.png',
                          height: 40,
                          fit: BoxFit.contain,
                          semanticLabel: HomigoStrings.tr(lang, 'app_title'),
                        ),
                        const Spacer(),
                        HomigoDemoRibbon(
                          label: HomigoStrings.tr(lang, 'demo_badge'),
                        ),
                        const SizedBox(width: 8),
                        HomigoLanguageToggle(
                          current: lang,
                          onChanged: (LanguageCode next) => ref
                              .read(languageProvider.notifier)
                              .setLanguage(next),
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Text(
                      _otpSent
                          ? HomigoStrings.tr(lang, 'otp_title')
                          : HomigoStrings.tr(lang, 'greeting'),
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _otpSent
                          ? '${HomigoStrings.tr(lang, 'otp_subtitle')} ${_phoneCtrl.text}'
                          : HomigoStrings.tr(lang, 'tagline'),
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            color: HomigoColors.slate,
                          ),
                    ),
                    const SizedBox(height: 24),
                    if (!_otpSent) ...<Widget>[
                      HomigoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            HomigoPhoneField(
                              label: HomigoStrings.tr(lang, 'phone_label'),
                              controller: _phoneCtrl,
                              hint: HomigoStrings.tr(lang, 'phone_hint'),
                              errorText: _phoneError,
                              onChanged: (_) {
                                if (_phoneError != null) {
                                  setState(() => _phoneError = null);
                                }
                              },
                            ),
                            const SizedBox(height: 16),
                            HomigoPrimaryButton(
                              label: HomigoStrings.tr(lang, 'send_otp'),
                              icon: LucideIcons.messageCircle,
                              loading: _sending,
                              onPressed: offline ? null : _sendOtp,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (settings.demoMode)
                        HomigoCard(
                          color: HomigoColors.tealTint,
                          borderColor: HomigoColors.primary.withValues(alpha: 0.25),
                          onTap: () {
                            _phoneCtrl.text = '0300-1234567';
                            setState(() => _phoneError = null);
                          },
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.sparkles,
                                size: 18,
                                color: HomigoColors.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  HomigoStrings.tr(lang, 'patient_demo_hint'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: HomigoColors.primary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ] else ...<Widget>[
                      HomigoCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            HomigoOtpField(
                              key: _otpKey,
                              hasError: _otpError,
                              isSuccess: _otpSuccess,
                              onChanged: (String code) {
                                _currentOtp = code;
                                if (_otpError) {
                                  setState(() {
                                    _otpError = false;
                                    _otpStatusError = null;
                                  });
                                }
                              },
                              onCompleted: _verifyOtp,
                            ),
                            if (_otpStatusError != null) ...<Widget>[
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
                                      _otpStatusError!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: HomigoColors.error),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 16),
                            HomigoPrimaryButton(
                              label: HomigoStrings.tr(lang, 'verify'),
                              loading: _verifying,
                              onPressed: (_currentOtp.length == 6 && !offline)
                                  ? () => _verifyOtp(_currentOtp)
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                TextButton(
                                  onPressed: () {
                                    _resendTimer?.cancel();
                                    setState(() {
                                      _otpSent = false;
                                      _otpError = false;
                                      _otpStatusError = null;
                                      _currentOtp = '';
                                    });
                                  },
                                  child: Text(
                                    HomigoStrings.tr(lang, 'change_number'),
                                  ),
                                ),
                                TextButton(
                                  onPressed:
                                      (_resendSeconds == 0 && !offline && !_sending)
                                          ? _sendOtp
                                          : null,
                                  child: Text(
                                    _resendSeconds > 0
                                        ? '${HomigoStrings.tr(lang, 'resend_in')} ${_resendSeconds}s'
                                        : HomigoStrings.tr(lang, 'resend_otp'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (_showDemoHint || settings.demoMode) ...<Widget>[
                        const SizedBox(height: 12),
                        HomigoCard(
                          color: HomigoColors.accentTint,
                          borderColor:
                              HomigoColors.accent.withValues(alpha: 0.45),
                          onTap: () => _otpKey.currentState?.setCode('123456'),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                LucideIcons.keyRound,
                                size: 18,
                                color: HomigoColors.onAccent,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  HomigoStrings.tr(lang, 'demo_quick_fill'),
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(color: HomigoColors.onAccent),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                    const SizedBox(height: 24),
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
}
