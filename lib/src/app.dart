import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_config.dart';
import 'core/theme/spark_theme.dart';
import 'features/coordinator/assistance_coordinator.dart';
import 'features/home/screens/home_screen.dart';
import 'features/navigation/screens/destination_screen.dart';
import 'features/onboarding/screens/onboarding_screen.dart';
import 'features/onboarding/screens/setup_wizard_screen.dart';
import 'features/settings/screens/settings_screen.dart';
import 'features/vision/screens/active_assistance_screen.dart';
import 'features/voice/screens/voice_interaction_screen.dart';

/// Root Spark MaterialApp powered by Riverpod [assistanceCoordinatorProvider].
class SparkApp extends ConsumerStatefulWidget {
  const SparkApp({super.key, this.startAtHome = false});

  final bool startAtHome;

  @override
  ConsumerState<SparkApp> createState() => _SparkAppState();
}

class _SparkAppState extends ConsumerState<SparkApp> {
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
      if (widget.startAtHome) {
        coordinator.completeSetup();
      } else {
        coordinator.syncDevicePermissions();
      }
    });
  }

  void _push(Widget screen) {
    _navKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  void _replaceRoot(Widget screen) {
    _navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => screen),
      (_) => false,
    );
  }

  void _openSettings({bool focusAccessibility = false}) {
    _push(
      SettingsScreen(
        focusAccessibility: focusAccessibility,
        onRerunSetup: _openSetupWizard,
        onOpenOnboarding: _openOnboarding,
      ),
    );
  }

  void _openSetupWizard() {
    _push(SetupWizardScreen(onFinished: () => _replaceRoot(_buildHome())));
  }

  void _openOnboarding() {
    _push(
      OnboardingScreen(
        onGetStarted: _openSetupWizard,
        onSkip: () {
          ref.read(assistanceCoordinatorProvider.notifier).completeOnboarding();
          _replaceRoot(_buildHome());
        },
        onOpenAccessibility: () => _openSettings(focusAccessibility: true),
      ),
    );
  }

  void _openVoice({bool autoTriggerHeySpark = false}) {
    _push(
      VoiceInteractionScreen(
        autoTriggerHeySpark: autoTriggerHeySpark,
        onOpenDestinationRoute: (dest) {
          _navKey.currentState?.pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => _buildDestinationScreen(initialDestination: dest),
            ),
          );
        },
        onStartScanSurroundings: () {
          _navKey.currentState?.pushReplacement(
            MaterialPageRoute<void>(builder: (_) => _buildActiveAssistance()),
          );
        },
      ),
    );
  }

  Widget _buildDestinationScreen({String? initialDestination}) {
    return DestinationScreen(
      initialDestination: initialDestination,
      onStartNavigation: () {
        _navKey.currentState?.pushReplacement(
          MaterialPageRoute<void>(builder: (_) => _buildActiveAssistance()),
        );
      },
    );
  }

  Widget _buildActiveAssistance() {
    return ActiveAssistanceScreen(
      onStopAssistance: () => _replaceRoot(_buildHome()),
    );
  }

  Widget _buildHome() {
    return HomeScreen(
      onOpenVoice: () => _openVoice(autoTriggerHeySpark: false),
      onStartAssistance: () async {
        await ref
            .read(assistanceCoordinatorProvider.notifier)
            .startWalkingNavigation();
        _push(_buildActiveAssistance());
      },
      onNavigateToDestination: () => _push(_buildDestinationScreen()),
      onScanSurroundings: () async {
        await ref
            .read(assistanceCoordinatorProvider.notifier)
            .startScanSurroundings();
        _push(_buildActiveAssistance());
      },
      onOpenSettings: () => _openSettings(focusAccessibility: false),
      onOpenAccessibility: () => _openSettings(focusAccessibility: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(
      assistanceCoordinatorProvider.select((s) => s.settings),
    );

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      navigatorKey: _navKey,
      theme: SparkTheme.build(settings.themeVariant),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final currentScale = media.textScaler.scale(1.0);
        final combinedScale = (currentScale * settings.textScaleChoice.factor)
            .clamp(1.0, 2.2);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(combinedScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: (widget.startAtHome || settings.onboardingCompleted)
          ? _buildHome()
          : OnboardingScreen(
              onGetStarted: _openSetupWizard,
              onSkip: () {
                ref
                    .read(assistanceCoordinatorProvider.notifier)
                    .completeOnboarding();
                _replaceRoot(_buildHome());
              },
              onOpenAccessibility: () =>
                  _openSettings(focusAccessibility: true),
            ),
    );
  }
}
