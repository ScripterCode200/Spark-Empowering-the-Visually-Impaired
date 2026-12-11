import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../../shared/widgets/voice_pulse_orb.dart';
import '../../coordinator/assistance_coordinator.dart';
import '../services/voice_service.dart';

/// Dedicated Voice Interaction screen connected to Riverpod [AssistanceCoordinator].
class VoiceInteractionScreen extends ConsumerStatefulWidget {
  const VoiceInteractionScreen({
    super.key,
    required this.onOpenDestinationRoute,
    required this.onStartScanSurroundings,
    this.autoTriggerHeySpark = false,
  });

  final void Function(String destination) onOpenDestinationRoute;
  final VoidCallback onStartScanSurroundings;
  final bool autoTriggerHeySpark;

  @override
  ConsumerState<VoiceInteractionScreen> createState() =>
      _VoiceInteractionScreenState();
}

class _VoiceInteractionScreenState
    extends ConsumerState<VoiceInteractionScreen> {
  final TextEditingController _commandController = TextEditingController();
  bool _showQuickPhrases = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
      if (widget.autoTriggerHeySpark) {
        coordinator.triggerHeySparkWakeWord();
      } else {
        coordinator.resetVoiceSession();
      }
    });
  }

  @override
  void dispose() {
    _commandController.dispose();
    super.dispose();
  }

  Future<void> _submitCommand(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _commandController.clear();
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
    final outcome = await coordinator.submitVoiceCommand(trimmed);
    if (!mounted) return;

    if (outcome == VoiceCommandOutcome.startObstacleAssistance) {
      await coordinator.startScanSurroundings();
      if (mounted) widget.onStartScanSurroundings();
    } else if (outcome == VoiceCommandOutcome.startFreeWalk) {
      await coordinator.startWalkingNavigation();
      if (mounted) widget.onStartScanSurroundings();
    } else if (outcome == VoiceCommandOutcome.stopAssistance) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistanceCoordinatorProvider);
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
    final voiceState = state.voiceState;

    final isListeningOrActive =
        voiceState == VoiceInteractionState.listening ||
        voiceState == VoiceInteractionState.wakeWordDetected ||
        voiceState == VoiceInteractionState.processing ||
        state.isMicListening;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hey Spark'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close voice interaction',
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _showQuickPhrases
                  ? Icons.keyboard_hide_rounded
                  : Icons.tune_rounded,
            ),
            tooltip: _showQuickPhrases
                ? 'Hide quick commands'
                : 'Show quick commands',
            onPressed: () =>
                setState(() => _showQuickPhrases = !_showQuickPhrases),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: StatusPill(
                  icon: _stateIcon(voiceState),
                  label: voiceState.title,
                  tone: _stateTone(voiceState),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: VoicePulseOrb(
                  size: 136,
                  isActive: isListeningOrActive,
                  reduceMotion: state.settings.reduceMotion,
                  icon: state.isMicListening
                      ? Icons.hearing_rounded
                      : _stateIcon(voiceState),
                  semanticLabel: state.isMicListening
                      ? 'Listening on microphone'
                      : voiceState.title,
                  semanticHint: state.isMicListening
                      ? 'Double tap to stop listening'
                      : 'Double tap to speak using your phone microphone',
                  onTap: state.isMicListening
                      ? coordinator.stopLiveMicrophoneListening
                      : coordinator.startLiveMicrophoneListening,
                ),
              ),
              const SizedBox(height: 18),
              Semantics(
                liveRegion: true,
                child: Column(
                  children: [
                    Text(
                      state.isMicListening
                          ? 'Listening on Microphone...'
                          : voiceState.title,
                      textAlign: TextAlign.center,
                      style: textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.micFeedbackMessage.isNotEmpty
                          ? state.micFeedbackMessage
                          : voiceState.subtitle,
                      textAlign: TextAlign.center,
                      style: textTheme.bodyLarge?.copyWith(
                        color: palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SparkActionButton(
                label: state.isMicListening
                    ? 'Stop Microphone'
                    : 'Tap Microphone to Speak',
                icon: state.isMicListening
                    ? Icons.stop_rounded
                    : Icons.mic_rounded,
                onPressed: state.isMicListening
                    ? coordinator.stopLiveMicrophoneListening
                    : coordinator.startLiveMicrophoneListening,
              ),
              if (state.recognizedPreview.isNotEmpty) ...[
                const SizedBox(height: 18),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Recognized command', style: textTheme.bodyMedium),
                        const SizedBox(height: 6),
                        Text(
                          '"${state.recognizedPreview}"',
                          style: textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (voiceState == VoiceInteractionState.confirmingDestination &&
                  state.pendingDestination != null) ...[
                const SizedBox(height: 20),
                SparkActionButton(
                  label: 'Route to ${state.pendingDestination!}',
                  icon: Icons.navigation_rounded,
                  onPressed: () =>
                      widget.onOpenDestinationRoute(state.pendingDestination!),
                ),
                const SizedBox(height: 12),
                SparkActionButton(
                  label: 'Change Destination',
                  icon: Icons.edit_location_alt_rounded,
                  tone: SparkButtonTone.secondary,
                  onPressed: coordinator.startLiveMicrophoneListening,
                ),
              ],
              if (voiceState == VoiceInteractionState.notUnderstood) ...[
                const SizedBox(height: 20),
                SparkActionButton(
                  label: 'Try Speaking Again',
                  icon: Icons.mic_rounded,
                  onPressed: coordinator.startLiveMicrophoneListening,
                ),
              ],
              if (state.transcript.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text('Conversation', style: textTheme.titleLarge),
                const SizedBox(height: 12),
                for (final turn in state.transcript) ...[
                  _TranscriptBubble(turn: turn),
                  const SizedBox(height: 10),
                ],
              ],
              if (_showQuickPhrases) ...[
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quick Voice Phrases & Typed Input',
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Use your phone microphone above, or tap/type any command below.',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 14),
                        SparkActionButton(
                          label: 'Simulate "Hey Spark"',
                          icon: Icons.bolt_rounded,
                          tone: SparkButtonTone.secondary,
                          onPressed: coordinator.triggerHeySparkWakeWord,
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            _QuickPhraseChip(
                              label: '"I want to go for a walk."',
                              onTap: () =>
                                  _submitCommand('I want to go for a walk.'),
                            ),
                            _QuickPhraseChip(
                              label: '"Jaipur Railway Station"',
                              onTap: () =>
                                  _submitCommand('Jaipur Railway Station'),
                            ),
                            _QuickPhraseChip(
                              label: '"Hey Spark, take me home."',
                              onTap: () =>
                                  _submitCommand('Hey Spark, take me home.'),
                            ),
                            _QuickPhraseChip(
                              label: '"Hey Spark, start obstacle assistance."',
                              onTap: () => _submitCommand(
                                'Hey Spark, start obstacle assistance.',
                              ),
                            ),
                            _QuickPhraseChip(
                              label: '"Hey Spark, turn on high contrast mode."',
                              onTap: () => _submitCommand(
                                'Hey Spark, turn on high contrast mode.',
                              ),
                            ),
                            _QuickPhraseChip(
                              label: '"Hey Spark, repeat the last instruction."',
                              onTap: () => _submitCommand(
                                'Hey Spark, repeat the last instruction.',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _commandController,
                                textInputAction: TextInputAction.send,
                                onSubmitted: _submitCommand,
                                decoration: InputDecoration(
                                  labelText: 'Type command or destination',
                                  hintText: 'e.g. Jaipur Railway Station',
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              height: 64,
                              child: FilledButton(
                                onPressed: () =>
                                    _submitCommand(_commandController.text),
                                child: const Text('Send'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  IconData _stateIcon(VoiceInteractionState state) {
    return switch (state) {
      VoiceInteractionState.ready => Icons.mic_none_rounded,
      VoiceInteractionState.wakeWordDetected => Icons.bolt_rounded,
      VoiceInteractionState.listening => Icons.mic_rounded,
      VoiceInteractionState.processing => Icons.graphic_eq_rounded,
      VoiceInteractionState.confirmingDestination => Icons.near_me_rounded,
      VoiceInteractionState.completed => Icons.check_circle_rounded,
      VoiceInteractionState.notUnderstood => Icons.error_outline_rounded,
    };
  }

  StatusTone _stateTone(VoiceInteractionState state) {
    return switch (state) {
      VoiceInteractionState.ready => StatusTone.neutral,
      VoiceInteractionState.wakeWordDetected => StatusTone.active,
      VoiceInteractionState.listening => StatusTone.active,
      VoiceInteractionState.processing => StatusTone.active,
      VoiceInteractionState.confirmingDestination => StatusTone.caution,
      VoiceInteractionState.completed => StatusTone.safe,
      VoiceInteractionState.notUnderstood => StatusTone.danger,
    };
  }
}

class _TranscriptBubble extends StatelessWidget {
  const _TranscriptBubble({required this.turn});

  final VoiceTurn turn;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final isSpark = turn.speaker == VoiceSpeaker.spark;

    return Semantics(
      label: '${isSpark ? "Spark said" : "You said"}: ${turn.text}',
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSpark ? palette.surfaceElevated : palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSpark && palette.isHighContrast
                ? palette.primary
                : palette.border,
            width: palette.isHighContrast ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isSpark ? 'Spark' : 'You',
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isSpark ? palette.accent : palette.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(turn.text, style: textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}

class _QuickPhraseChip extends StatelessWidget {
  const _QuickPhraseChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: OutlinedButton(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          side: BorderSide(color: palette.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(label),
      ),
    );
  }
}
