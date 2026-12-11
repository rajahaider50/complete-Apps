import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:homigo_core/homigo_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/providers/app_providers.dart';

/// 3-slide bilingual onboarding carousel with Skip, Get Started & disclaimer (P1).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _index = 0;

  static const List<({String image, String titleKey, String bodyKey})> _slides =
      <({String image, String titleKey, String bodyKey})>[
    (
      image: 'assets/images/onboarding_1.jpg',
      titleKey: 'onboarding_1_title',
      bodyKey: 'onboarding_1_body',
    ),
    (
      image: 'assets/images/onboarding_2.jpg',
      titleKey: 'onboarding_2_title',
      bodyKey: 'onboarding_2_body',
    ),
    (
      image: 'assets/images/onboarding_3.jpg',
      titleKey: 'onboarding_3_title',
      bodyKey: 'onboarding_3_body',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(seenOnboardingProvider.notifier).markSeen();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final LanguageCode lang = ref.watch(languageProvider);
    final bool isLast = _index == _slides.length - 1;

    return Scaffold(
      backgroundColor: HomigoColors.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            children: <Widget>[
              Row(
                children: <Widget>[
                  HomigoDemoRibbon(label: HomigoStrings.tr(lang, 'demo_badge')),
                  const Spacer(),
                  HomigoLanguageToggle(
                    current: lang,
                    onChanged: (LanguageCode next) =>
                        ref.read(languageProvider.notifier).setLanguage(next),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: _finishOnboarding,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    child: Text(HomigoStrings.tr(lang, 'onboarding_skip')),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (int i) => setState(() => _index = i),
                  itemBuilder: (BuildContext ctx, int i) {
                    final slide = _slides[i];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(24),
                            child: Image.asset(
                              slide.image,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              semanticLabel:
                                  HomigoStrings.tr(lang, slide.titleKey),
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          HomigoStrings.tr(lang, slide.titleKey),
                          textAlign: TextAlign.center,
                          style: Theme.of(ctx).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          HomigoStrings.tr(lang, slide.bodyKey),
                          textAlign: TextAlign.center,
                          style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(
                                color: HomigoColors.slate,
                              ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List<Widget>.generate(_slides.length, (int i) {
                  final bool active = i == _index;
                  return AnimatedContainer(
                    duration: HomigoMotion.base,
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? HomigoColors.primary : HomigoColors.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),
              HomigoPrimaryButton(
                label: isLast
                    ? HomigoStrings.tr(lang, 'onboarding_get_started')
                    : HomigoStrings.tr(lang, 'next'),
                icon: isLast ? LucideIcons.arrowRight : null,
                onPressed: () {
                  if (isLast) {
                    _finishOnboarding();
                  } else {
                    _pageController.nextPage(
                      duration: HomigoMotion.base,
                      curve: HomigoMotion.enterCurve,
                    );
                  }
                },
              ),
              const SizedBox(height: 12),
              HomigoDisclaimerBanner(
                text: HomigoStrings.tr(lang, 'disclaimer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
