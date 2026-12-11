import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:homigo_core/homigo_core.dart';

import '../../core/providers/app_providers.dart';

/// Animated brand splash displayed during auth/profile bootstrap (P1).
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final LanguageCode lang = ref.watch(languageProvider);
    return Scaffold(
      backgroundColor: HomigoColors.surface,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              const SizedBox(height: 16),
              Column(
                children: <Widget>[
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.92, end: 1.0),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.easeOutCubic,
                    builder:
                        (BuildContext ctx, double scale, Widget? child) {
                      return Transform.scale(scale: scale, child: child);
                    },
                    child: Image.asset(
                      'assets/images/homigo_logo_stacked.png',
                      width: 196,
                      fit: BoxFit.contain,
                      semanticLabel: HomigoStrings.tr(lang, 'app_title'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    HomigoStrings.tr(lang, 'tagline'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: HomigoColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 24),
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(strokeWidth: 2.6),
                  ),
                ],
              ),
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
