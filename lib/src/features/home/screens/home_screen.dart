import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/permissions/permission_service.dart';
import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/spark_logo.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../../shared/widgets/voice_pulse_orb.dart';
import '../../coordinator/assistance_coordinator.dart';
import '../../voice/services/voice_service.dart';

/// Screen B: Spark Home Screen.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onOpenVoice,
    required this.onStartAssistance,
    required this.onNavigateToDestination,
    required this.onScanSurroundings,
    required this.onOpenSettings,
    required this.onOpenAccessibility,
  });

  final VoidCallback onOpenVoice;
  final VoidCallback onStartAssistance;
  final VoidCallback onNavigateToDestination;
  final VoidCallback onScanSurroundings;
  final VoidCallback onOpenSettings;
  final VoidCallback onOpenAccessibility;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistanceCoordinatorProvider);
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);

    final wakeState = coordinator.wakeWordState;
    final micPermission = state.permissionState(SparkPermissionType.microphone);
    final wakeArmed = wakeState == WakeWordListeningState.demoArmed;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SparkLogo(size: 56),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            "Hello, I'm Spark.",
                            style: textTheme.headlineMedium,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Mic: ${micPermission.label}',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusPill(
                  icon: wakeArmed
                      ? Icons.hearing_rounded
                      : Icons.mic_none_rounded,
                  label: wakeState.statusLabel,
                  tone: wakeArmed ? StatusTone.active : StatusTone.neutral,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 24,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(
                    color: palette.isHighContrast
                        ? palette.primary
                        : palette.border,
                    width: palette.isHighContrast ? 2.5 : 1.2,
                  ),
                ),
                child: Column(
                  children: [
                    VoicePulseOrb(
                      onTap: onOpenVoice,
                      isActive: wakeArmed,
                      reduceMotion: state.settings.reduceMotion,
                      semanticLabel: wakeArmed
                          ? 'Spark voice assistant, Hey Spark ready'
                          : 'Speak to Spark microphone button',
                      semanticHint: 'Double tap to open voice interaction',
                    ),
                    const SizedBox(height: 18),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        'Ready when you are.',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineSmall,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      wakeArmed
                          ? 'Say "Hey Spark" or tap the microphone to speak.'
                          : 'Tap the microphone to give a voice command.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyLarge?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SparkActionButton(
                label: 'Start Assistance',
                subtitle: 'Live AI camera hazard detection + GPS monitoring',
                icon: Icons.directions_walk_rounded,
                onPressed: onStartAssistance,
              ),
              const SizedBox(height: 14),
              SparkActionButton(
                label: 'Navigate to Destination',
                subtitle: 'Voice or typed walking route with AI obstacle alerts',
                icon: Icons.near_me_rounded,
                tone: SparkButtonTone.secondary,
                onPressed: onNavigateToDestination,
              ),
              const SizedBox(height: 14),
              SparkActionButton(
                label: 'Scan Surroundings',
                subtitle: 'Real-time YOLO camera scan with spoken cues',
                icon: Icons.radar_rounded,
                tone: SparkButtonTone.secondary,
                onPressed: onScanSurroundings,
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SparkActionButton(
                      label: 'Settings',
                      icon: Icons.settings_rounded,
                      tone: SparkButtonTone.subtle,
                      onPressed: onOpenSettings,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SparkActionButton(
                      label: 'Accessibility',
                      icon: Icons.accessibility_new_rounded,
                      tone: SparkButtonTone.subtle,
                      onPressed: onOpenAccessibility,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
