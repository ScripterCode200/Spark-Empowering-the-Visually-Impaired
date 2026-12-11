import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/spark_logo.dart';
import '../../coordinator/assistance_coordinator.dart';

/// Screen A: Welcome & Onboarding.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onGetStarted,
    required this.onSkip,
    required this.onOpenAccessibility,
  });

  final VoidCallback onGetStarted;
  final VoidCallback onSkip;
  final VoidCallback onOpenAccessibility;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingPageData> _pages = [
    _OnboardingPageData(
      useLogo: true,
      icon: Icons.bolt_rounded,
      eyebrow: 'Welcome to Spark',
      title: 'Walk with calm, spoken confidence.',
      body:
          'Spark combines on-device AI camera vision, outdoor walking navigation, and spoken + vibration alerts using only your smartphone.',
    ),
    _OnboardingPageData(
      useLogo: false,
      icon: Icons.record_voice_over_rounded,
      eyebrow: 'Voice & Navigation',
      title: 'Say "Hey Spark" or tap to speak.',
      body:
          'Ask to walk to a destination or scan your surroundings. Spark speaks turn-by-turn walking cues and prioritizes obstacle warnings immediately.',
    ),
    _OnboardingPageData(
      useLogo: false,
      icon: Icons.vibration_rounded,
      eyebrow: 'Safety & Alerts',
      title: 'Spoken warnings and distinct haptics.',
      body:
          'Objects detected ahead are announced by region (left, ahead, right) with distinct vibration patterns. Spark assists your mobility alongside a white cane or guide aid.',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextOrStart(bool reduceMotion) {
    if (_currentPage < _pages.length - 1) {
      if (reduceMotion) {
        _pageController.jumpToPage(_currentPage + 1);
      } else {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
      }
    } else {
      widget.onGetStarted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = ref.watch(
      assistanceCoordinatorProvider.select((s) => s.settings.reduceMotion),
    );

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Page ${_currentPage + 1} of ${_pages.length}',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: TextButton(
                      onPressed: widget.onSkip,
                      child: const Text(
                        'Skip introduction',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _pages.length,
                  onPageChanged: (index) => setState(() => _currentPage = index),
                  itemBuilder: (context, index) {
                    final page = _pages[index];
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(
                            child: page.useLogo
                                ? const SparkLogo(size: 112)
                                : Container(
                                    width: 112,
                                    height: 112,
                                    decoration: BoxDecoration(
                                      color: palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(32),
                                      border: Border.all(
                                        color: palette.isHighContrast
                                            ? palette.primary
                                            : palette.border,
                                        width: palette.isHighContrast ? 2 : 1.2,
                                      ),
                                    ),
                                    child: Icon(
                                      page.icon,
                                      size: 56,
                                      color: palette.primary,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 32),
                          Text(
                            page.eyebrow,
                            style: textTheme.titleMedium?.copyWith(
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Semantics(
                            header: true,
                            child: Text(
                              page.title,
                              style: textTheme.displaySmall,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            page.body,
                            style: textTheme.bodyLarge?.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_pages.length, (index) {
                  final active = index == _currentPage;
                  return Semantics(
                    label:
                        'Slide ${index + 1} of ${_pages.length}${active ? ", current" : ""}',
                    child: AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      width: active ? 28 : 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: active ? palette.primary : palette.border,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 20),
              SparkActionButton(
                label: _currentPage < _pages.length - 1
                    ? 'Next'
                    : 'Get Started',
                icon: _currentPage < _pages.length - 1
                    ? Icons.arrow_forward_rounded
                    : Icons.check_circle_outline_rounded,
                onPressed: () => _nextOrStart(reduceMotion),
              ),
              const SizedBox(height: 12),
              SparkActionButton(
                label: 'Accessibility settings',
                icon: Icons.accessibility_new_rounded,
                tone: SparkButtonTone.secondary,
                onPressed: widget.onOpenAccessibility,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingPageData {
  const _OnboardingPageData({
    required this.useLogo,
    required this.icon,
    required this.eyebrow,
    required this.title,
    required this.body,
  });

  final bool useLogo;
  final IconData icon;
  final String eyebrow;
  final String title;
  final String body;
}
