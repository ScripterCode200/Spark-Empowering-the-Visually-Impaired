import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/accessibility/accessibility_models.dart';
import '../../../core/permissions/permission_service.dart';
import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../coordinator/assistance_coordinator.dart';

/// Screen E: Settings & Accessibility Preferences.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    required this.onRerunSetup,
    required this.onOpenOnboarding,
    this.focusAccessibility = false,
  });

  final VoidCallback onRerunSetup;
  final VoidCallback onOpenOnboarding;
  final bool focusAccessibility;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _homeController;

  @override
  void initState() {
    super.initState();
    _homeController = TextEditingController(
      text: ref
          .read(assistanceCoordinatorProvider)
          .settings
          .homeDestination,
    );
  }

  @override
  void dispose() {
    _homeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistanceCoordinatorProvider);
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
    final settings = state.settings;
    final micState = state.permissionState(SparkPermissionType.microphone);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.focusAccessibility
              ? 'Accessibility Settings'
              : 'Settings & Accessibility',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SectionHeader(title: 'Appearance & Vision'),
              const SizedBox(height: 12),
              for (final variant in SparkThemeVariant.values) ...[
                _ChoiceCard(
                  title: variant.label,
                  subtitle: variant.description,
                  selected: settings.themeVariant == variant,
                  icon: switch (variant) {
                    SparkThemeVariant.light => Icons.light_mode_rounded,
                    SparkThemeVariant.dark => Icons.dark_mode_rounded,
                    SparkThemeVariant.highContrast => Icons.contrast_rounded,
                  },
                  onTap: () => coordinator.setThemeVariant(variant),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 14),
              Text('Text Size', style: textTheme.titleLarge),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < TextScaleChoice.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _CompactToggleButton(
                        label: TextScaleChoice.values[i].label,
                        selected:
                            settings.textScaleChoice ==
                            TextScaleChoice.values[i],
                        onTap: () => coordinator.setTextScaleChoice(
                          TextScaleChoice.values[i],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              _SwitchCard(
                title: 'Reduce Motion',
                subtitle: 'Minimizes pulse animations for visual comfort',
                value: settings.reduceMotion,
                onChanged: coordinator.setReduceMotion,
              ),

              const SizedBox(height: 28),
              const _SectionHeader(title: 'AI Detection Sensitivity'),
              const SizedBox(height: 12),
              for (final sens in DetectionSensitivity.values) ...[
                _ChoiceCard(
                  title: sens.label,
                  subtitle:
                      '${sens.description} (min ${(sens.confidenceThreshold * 100).round()}%)',
                  selected: settings.detectionSensitivity == sens,
                  icon: Icons.radar_rounded,
                  onTap: () => coordinator.setDetectionSensitivity(sens),
                ),
                const SizedBox(height: 10),
              ],

              const SizedBox(height: 28),
              const _SectionHeader(title: 'Speech, Volume & Voice'),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Alert Volume (${(settings.alertVolume * 100).round()}%)',
                        style: textTheme.titleMedium,
                      ),
                      Slider(
                        value: settings.alertVolume,
                        min: 0.2,
                        max: 1.0,
                        divisions: 8,
                        label: '${(settings.alertVolume * 100).round()}%',
                        onChanged: coordinator.setAlertVolume,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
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
                                  '"Hey Spark" Wake Word',
                                  style: textTheme.titleLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Opt-in foreground mode. Mic permission: ${micState.label}.',
                                  style: textTheme.bodyMedium,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Switch(
                            value: settings.wakeWordOptIn,
                            onChanged: coordinator.setWakeWordOptIn,
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      StatusPill(
                        icon: Icons.hearing_rounded,
                        label: coordinator.wakeWordState.statusLabel,
                        tone: settings.wakeWordOptIn
                            ? StatusTone.active
                            : StatusTone.neutral,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Voice Language', style: textTheme.titleLarge),
              const SizedBox(height: 10),
              for (final lang in VoiceLanguage.values) ...[
                _ChoiceCard(
                  title: lang.label,
                  subtitle: 'Speech locale ${lang.localeCode}',
                  selected: settings.voiceLanguage == lang,
                  icon: Icons.translate_rounded,
                  onTap: () => coordinator.setVoiceLanguage(lang),
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              Text('Speech Rate', style: textTheme.titleLarge),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < SpeechSpeed.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _CompactToggleButton(
                        label: SpeechSpeed.values[i].label,
                        selected:
                            settings.speechSpeed == SpeechSpeed.values[i],
                        onTap: () =>
                            coordinator.setSpeechSpeed(SpeechSpeed.values[i]),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 28),
              const _SectionHeader(title: 'Vibration & Shortcuts'),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < VibrationLevel.values.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: _CompactToggleButton(
                        label: VibrationLevel.values[i].label,
                        selected:
                            settings.vibrationLevel == VibrationLevel.values[i],
                        onTap: () => coordinator.setVibrationLevel(
                          VibrationLevel.values[i],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Saved Home Destination',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Used when you say "Hey Spark, take me home."',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _homeController,
                        onSubmitted: coordinator.setHomeDestination,
                        onChanged: coordinator.setHomeDestination,
                        decoration: InputDecoration(
                          labelText: 'Home address or landmark',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(color: palette.border),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              SparkActionButton(
                label: 'Run Initial Setup Wizard',
                icon: Icons.tune_rounded,
                tone: SparkButtonTone.secondary,
                onPressed: widget.onRerunSetup,
              ),
              const SizedBox(height: 12),
              SparkActionButton(
                label: 'View Welcome Introduction',
                icon: Icons.help_outline_rounded,
                tone: SparkButtonTone.subtle,
                onPressed: widget.onOpenOnboarding,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    return Semantics(
      header: true,
      child: Text(
        title,
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
          color: palette.accent,
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final IconData icon;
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
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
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
                    icon,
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
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected ? palette.primary : palette.border,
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

class _CompactToggleButton extends StatelessWidget {
  const _CompactToggleButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Material(
          color: selected ? palette.primary : palette.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? palette.primary : palette.border,
                  width: palette.isHighContrast ? 2 : 1.2,
                ),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: selected ? palette.onPrimary : palette.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchCard extends StatelessWidget {
  const _SwitchCard({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 72),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          child: Row(
            children: [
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
              const SizedBox(width: 12),
              Semantics(
                label: title,
                toggled: value,
                child: Switch(value: value, onChanged: onChanged),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
