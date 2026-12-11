import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';

import '../../core/providers/app_providers.dart';

/// Animated Splash Screen (D1, §7.6):
/// Logo scales 0.9 -> 1 + fades in (400 ms), tagline reveals word-by-word
/// (60 ms stagger, 12 px up-fade), then routes according to session & status.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _logoController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  int _visibleWords = 0;
  Timer? _wordTimer;
  Timer? _routeTimer;
  bool _routed = false;

  @override
  void initState() {
    super.initState();
    _logoController = AnimationController(
      vsync: this,
      duration: HomigoMotion.splashLogo,
    );
    _logoScale = Tween<double>(begin: 0.9, end: 1.0).animate(
      CurvedAnimation(parent: _logoController, curve: HomigoMotion.enterCurve),
    );
    _logoFade = CurvedAnimation(
      parent: _logoController,
      curve: HomigoMotion.enterCurve,
    );

    _logoController.forward();

    _wordTimer = Timer.periodic(HomigoMotion.taglineStagger, (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_visibleWords < 8) {
        setState(() => _visibleWords += 1);
      } else {
        timer.cancel();
      }
    });

    _routeTimer = Timer(const Duration(milliseconds: 1350), _navigateNext);
  }

  void _navigateNext() {
    if (!mounted || _routed) return;
    _routed = true;

    final user = ref.read(authUserProvider).valueOrNull;
    if (user == null) {
      context.go('/login');
      return;
    }

    final Professional? pro = ref.read(currentProfessionalProvider).valueOrNull;
    if (pro == null ||
        pro.status == ProfessionalStatus.draft ||
        pro.fullName.trim().isEmpty) {
      context.go('/register');
      return;
    }
    if (pro.status == ProfessionalStatus.approved) {
      context.go('/dashboard');
      return;
    }
    context.go('/status');
  }

  @override
  void dispose() {
    _wordTimer?.cancel();
    _routeTimer?.cancel();
    _logoController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final AppSettings settings =
        ref.watch(appSettingsProvider).valueOrNull ?? const AppSettings();
    final List<String> words = HomigoStrings.tr(lang, 'tagline').split(' ');
    final bool reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      backgroundColor: HomigoColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(HomigoSpacing.screenGutter),
          child: Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  HomigoDemoRibbon(
                    label: '${HomigoStrings.tr(lang, 'demo_badge')} · Pro',
                  ),
                  HomigoLanguageToggle(
                    current: lang,
                    onChanged: (LanguageCode next) =>
                        ref.read(languageProvider.notifier).setLanguage(next),
                  ),
                ],
              ),
              const Spacer(),
              FadeTransition(
                opacity: reduceMotion
                    ? const AlwaysStoppedAnimation<double>(1.0)
                    : _logoFade,
                child: ScaleTransition(
                  scale: reduceMotion
                      ? const AlwaysStoppedAnimation<double>(1.0)
                      : _logoScale,
                  child: Image.asset(
                    'assets/images/homigo_logo_stacked.png',
                    width: 176,
                    height: 176,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: List<Widget>.generate(words.length, (int i) {
                  final bool show = reduceMotion || i < _visibleWords;
                  return AnimatedSlide(
                    offset: show ? Offset.zero : const Offset(0, 0.35),
                    duration: HomigoMotion.base,
                    curve: HomigoMotion.enterCurve,
                    child: AnimatedOpacity(
                      opacity: show ? 1.0 : 0.0,
                      duration: HomigoMotion.base,
                      child: Text(
                        words[i],
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: HomigoColors.primary,
                                ),
                      ),
                    ),
                  );
                }),
              ),
              const Spacer(),
              HomigoDisclaimerBanner(
                text: settings.disclaimer.resolve(lang),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
