import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accessibility/accessibility_models.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../coordinator/assistance_coordinator.dart';

/// Initial Setup Wizard explaining each permission before requesting it,
/// configuring language, speech speed, vibration, and testing voice & haptics.
class SetupWizardScreen extends ConsumerStatefulWidget {
  const SetupWizardScreen({
    super.key,
    required this.onFinished,
  });

  final VoidCallback onFinished;

  @override
  ConsumerState<SetupWizardScreen> createState() => _SetupWizardScreenState();
}

class _SetupWizardScreenState extends ConsumerState<SetupWizardScreen> {
  static const int _totalSteps = 7;
  int _step = 0;

  void _nextStep() {
    if (_step < _totalSteps - 1) {
      setState(() => _step++);
    } else {
      ref.read(assistanceCoordinatorProvider.notifier).completeSetup();
      widget.onFinished();
    }
  }

  void _prevStep() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistanceCoordinatorProvider);
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text('Initial Setup (${_step + 1}/$_totalSteps)'),
        leading: IconButton(
          onPressed: _prevStep,
          tooltip: _step == 0 ? 'Close setup' : 'Previous step',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label: 'Setup progress: step ${_step + 1} of $_totalSteps',
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: (_step + 1) / _totalSteps,
                    minHeight: 10,
                    backgroundColor: palette.surfaceElevated,
                    color: palette.primary,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: SingleChildScrollView(
                  child: _buildStepBody(
                    state,
                    coordinator,
                    textTheme,
                    palette,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SparkActionButton(
                label: _step == _totalSteps - 1
                    ? 'Finish Setup & Open Spark'
                    : 'Continue',
                icon: _step == _totalSteps - 1
                    ? Icons.check_circle_rounded
                    : Icons.arrow_forward_rounded,
                onPressed: _nextStep,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(
    AssistanceState state,
    AssistanceCoordinator coordinator,
    TextTheme textTheme,
    SparkPalette palette,
  ) {
    return switch (_step) {
      0 => _buildPermissionStep(
        SparkPermissionType.camera,
        Icons.videocam_rounded,
        state,
        coordinator,
        textTheme,
        palette,
      ),
      1 => _buildPermissionStep(
        SparkPermissionType.location,
        Icons.near_me_rounded,
        state,
        coordinator,
        textTheme,
        palette,
      ),
      2 => _buildPermissionStep(
        SparkPermissionType.microphone,
        Icons.mic_rounded,
        state,
        coordinator,
        textTheme,
        palette,
      ),
      3 => _buildPermissionStep(
        SparkPermissionType.notifications,
        Icons.notifications_active_rounded,
        state,
        coordinator,
        textTheme,
        palette,
      ),
      4 => _buildVoiceConfigStep(state, coordinator, textTheme, palette),
      5 => _buildHapticsAndWakeWordStep(
        state,
        coordinator,
        textTheme,
        palette,
      ),
      _ => _buildTestStep(state, coordinator, textTheme, palette),
    };
  }

  Widget _buildPermissionStep(
    SparkPermissionType type,
    IconData icon,
    AssistanceState state,
    AssistanceCoordinator coordinator,
    TextTheme textTheme,
    SparkPalette palette,
  ) {
    final permState = state.permissionState(type);
    final isGranted = permState == SparkPermissionState.granted;
    final isDenied = permState == SparkPermissionState.denied;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: palette.border),
          ),
          child: Icon(icon, size: 42, color: palette.primary),
        ),
        const SizedBox(height: 24),
        Semantics(
          header: true,
          child: Text(type.title, style: textTheme.headlineMedium),
        ),
        const SizedBox(height: 14),
        Text(type.purpose, style: textTheme.bodyLarge),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: palette.accent),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(type.whenUsed, style: textTheme.bodyMedium),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        StatusPill(
          icon: isGranted
              ? Icons.check_circle_rounded
              : (isDenied
                    ? Icons.pause_circle_outline_rounded
                    : Icons.help_outline_rounded),
          label: 'Status: ${permState.label}',
          tone: isGranted
              ? StatusTone.safe
              : (isDenied ? StatusTone.caution : StatusTone.neutral),
        ),
        const SizedBox(height: 24),
        SparkActionButton(
          label: isGranted
              ? '${type.title} Allowed'
              : 'Allow ${type.title}',
          icon: isGranted ? Icons.check_rounded : Icons.verified_user_rounded,
          onPressed: () => coordinator.requestPermission(type),
        ),
        const SizedBox(height: 12),
        SparkActionButton(
          label: 'Skip for now',
          icon: Icons.skip_next_rounded,
          tone: SparkButtonTone.secondary,
          onPressed: () {
            coordinator.skipPermission(type);
            _nextStep();
          },
        ),
      ],
    );
  }

  Widget _buildVoiceConfigStep(
    AssistanceState state,
    AssistanceCoordinator coordinator,
    TextTheme textTheme,
    SparkPalette palette,
  ) {
    final settings = state.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Voice Language & Speed', style: textTheme.headlineMedium),
        ),
        const SizedBox(height: 10),
        Text(
          'Choose the spoken language and speaking rate that feels clearest.',
          style: textTheme.bodyLarge?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 24),
        Text('Voice Language', style: textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final lang in VoiceLanguage.values) ...[
          _SelectableOptionTile(
            title: lang.label,
            subtitle: 'Locale ${lang.localeCode}',
            selected: settings.voiceLanguage == lang,
            onTap: () => coordinator.setVoiceLanguage(lang),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 20),
        Text('Speech Speed', style: textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final speed in SpeechSpeed.values) ...[
          _SelectableOptionTile(
            title: speed.label,
            subtitle: speed.description,
            selected: settings.speechSpeed == speed,
            onTap: () => coordinator.setSpeechSpeed(speed),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _buildHapticsAndWakeWordStep(
    AssistanceState state,
    AssistanceCoordinator coordinator,
    TextTheme textTheme,
    SparkPalette palette,
  ) {
    final settings = state.settings;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Vibration & "Hey Spark"', style: textTheme.headlineMedium),
        ),
        const SizedBox(height: 10),
        Text(
          'Set tactile alert strength and choose whether to opt in to "Hey Spark".',
          style: textTheme.bodyLarge?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 24),
        Text('Vibration Preference', style: textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final level in VibrationLevel.values) ...[
          _SelectableOptionTile(
            title: level.label,
            subtitle: level.description,
            selected: settings.vibrationLevel == level,
            onTap: () => coordinator.setVibrationLevel(level),
          ),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enable "Hey Spark" mode',
                            style: textTheme.titleLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Push-to-talk microphone button is always available as reliable fallback.',
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Semantics(
                      label: 'Enable Hey Spark wake word',
                      toggled: settings.wakeWordOptIn,
                      child: Switch(
                        value: settings.wakeWordOptIn,
                        onChanged: coordinator.setWakeWordOptIn,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                StatusPill(
                  icon: Icons.info_outline_rounded,
                  label: coordinator.wakeWordState.statusLabel,
                  tone: settings.wakeWordOptIn
                      ? StatusTone.active
                      : StatusTone.neutral,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTestStep(
    AssistanceState state,
    AssistanceCoordinator coordinator,
    TextTheme textTheme,
    SparkPalette palette,
  ) {
    final settings = state.settings;
    final isSpeaking = state.isSpeaking;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text('Test Voice & Vibration', style: textTheme.headlineMedium),
        ),
        const SizedBox(height: 10),
        Text(
          'Verify speaker audio and haptic alert pulses before entering Spark.',
          style: textTheme.bodyLarge?.copyWith(color: palette.textSecondary),
        ),
        const SizedBox(height: 24),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusPill(
                  icon: isSpeaking
                      ? Icons.graphic_eq_rounded
                      : Icons.volume_up_rounded,
                  label: isSpeaking
                      ? 'Speaking test phrase...'
                      : 'Voice speed: ${settings.speechSpeed.label}',
                  tone: isSpeaking ? StatusTone.active : StatusTone.neutral,
                ),
                const SizedBox(height: 14),
                Text(
                  '"${state.lastSpokenText}"',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 18),
                SparkActionButton(
                  label: isSpeaking ? 'Speaking...' : 'Run Voice Test',
                  icon: Icons.play_arrow_rounded,
                  onPressed: isSpeaking ? null : coordinator.runVoiceTest,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                StatusPill(
                  icon: Icons.vibration_rounded,
                  label: 'Vibration: ${settings.vibrationLevel.label}',
                  tone: settings.vibrationLevel == VibrationLevel.off
                      ? StatusTone.caution
                      : StatusTone.safe,
                ),
                const SizedBox(height: 14),
                Text(
                  'Feel the danger alert pulse pattern.',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 18),
                SparkActionButton(
                  label: 'Run Vibration Test',
                  icon: Icons.vibration_rounded,
                  tone: SparkButtonTone.secondary,
                  onPressed: coordinator.runVibrationTest,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SelectableOptionTile extends StatelessWidget {
  const _SelectableOptionTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $subtitle',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Material(
          color: selected ? palette.surfaceElevated : palette.surface,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? palette.primary : palette.border,
                  width: selected ? 2.5 : 1.2,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 28,
                    color: selected ? palette.primary : palette.textSecondary,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: textTheme.titleMedium),
                        const SizedBox(height: 2),
                        Text(subtitle, style: textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
