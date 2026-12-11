import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/accessibility/accessibility_models.dart';
import '../../../core/permissions/permission_service.dart';
import '../../hazard_detection/models/hazard_alert.dart';

/// Wake-word status for "Hey Spark". Kept strictly separate from STT commands.
enum WakeWordListeningState {
  disabled('Wake-word off — tap microphone to speak'),
  demoArmed('Hey Spark ready (Demo Mode — foreground only)');

  const WakeWordListeningState(this.statusLabel);

  final String statusLabel;
}

abstract class WakeWordService {
  bool get isNativeModelInstalled;
  WakeWordListeningState resolveState({
    required bool userOptedIn,
    required SparkPermissionState micPermission,
  });
}

class MilestoneWakeWordService implements WakeWordService {
  @override
  bool get isNativeModelInstalled => false;

  @override
  WakeWordListeningState resolveState({
    required bool userOptedIn,
    required SparkPermissionState micPermission,
  }) {
    if (!userOptedIn || micPermission != SparkPermissionState.granted) {
      return WakeWordListeningState.disabled;
    }
    return WakeWordListeningState.demoArmed;
  }
}

/// High-level spoken command outcomes.
enum VoiceCommandOutcome {
  askDestination,
  confirmNavigation,
  startObstacleAssistance,
  startFreeWalk,
  stopAssistance,
  repeatInstruction,
  enableHighContrast,
  notUnderstood,
}

class VoiceParseResult {
  const VoiceParseResult({
    required this.outcome,
    required this.spokenReply,
    this.destination,
  });

  final VoiceCommandOutcome outcome;
  final String spokenReply;
  final String? destination;
}

enum VoiceInteractionState {
  ready('Ready', 'Tap microphone to speak a command or destination.'),
  wakeWordDetected(
    'Hey Spark detected',
    'I\'m listening. What would you like to do?',
  ),
  listening('I\'m listening...', 'Speak clearly, e.g. "Jaipur Railway Station".'),
  processing('Processing command', 'Understanding your request...'),
  confirmingDestination(
    'Confirm destination',
    'Review route or start walking guidance.',
  ),
  completed('Command completed', 'Spark is ready with your next step.'),
  notUnderstood(
    'Command not understood',
    'I did not catch that clearly. Please tap to speak again.',
  );

  const VoiceInteractionState(this.title, this.subtitle);

  final String title;
  final String subtitle;
}

enum VoiceSpeaker { user, spark }

class VoiceTurn {
  const VoiceTurn({required this.speaker, required this.text});

  final VoiceSpeaker speaker;
  final String text;
}

/// Unified TTS + STT + priority-interruption voice service.
abstract class VoiceService {
  Future<void> speakImmediate(String text, {required AppSettings settings});
  Future<void> speakNavigation(String text, {required AppSettings settings});
  Future<void> speakHazardAlert(
    HazardAlert alert, {
    required AppSettings settings,
  });
  Future<void> stopSpeaking();

  Future<bool> startListening({
    required VoiceLanguage language,
    required void Function(String partial) onPartial,
    required void Function(String finalText) onFinal,
    required void Function(String error) onError,
  });
  Future<void> stopListening();

  VoiceParseResult parseCommand(
    String rawTranscript, {
    required bool awaitingDestination,
    required String homeDestination,
    required String lastSpokenInstruction,
  });
}

class DeviceVoiceService implements VoiceService {
  DeviceVoiceService() : _tts = FlutterTts(), _stt = SpeechToText();

  final FlutterTts _tts;
  final SpeechToText _stt;
  bool _ttsInitialized = false;
  bool _sttInitialized = false;
  bool _hazardSpeaking = false;
  String _latestWords = '';
  bool _deliveredFinal = false;

  Future<void> _ensureTts() async {
    if (_ttsInitialized) return;
    _ttsInitialized = true;
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setPitch(1.0);
    } catch (e) {
      debugPrint('TTS init note: $e');
    }
  }

  Future<void> _speakInternal(
    String text, {
    required AppSettings settings,
    required bool interrupt,
  }) async {
    try {
      await _ensureTts();
      if (interrupt) {
        await _tts.stop();
      }
      await _tts.setLanguage(settings.voiceLanguage.localeCode);
      await _tts.setSpeechRate(settings.speechSpeed.ttsRate);
      await _tts.setVolume(settings.alertVolume.clamp(0.1, 1.0));
      await _tts.speak(text);
    } catch (e) {
      debugPrint('TTS speak note: $e');
    }
  }

  @override
  Future<void> speakImmediate(
    String text, {
    required AppSettings settings,
  }) async {
    await _speakInternal(text, settings: settings, interrupt: true);
  }

  @override
  Future<void> speakNavigation(
    String text, {
    required AppSettings settings,
  }) async {
    // Never talk over an active danger/caution hazard alert.
    if (_hazardSpeaking) return;
    await _speakInternal(text, settings: settings, interrupt: false);
  }

  @override
  Future<void> speakHazardAlert(
    HazardAlert alert, {
    required AppSettings settings,
  }) async {
    final shouldInterrupt = alert.priority != AlertPriority.informational;
    _hazardSpeaking = true;
    try {
      await _speakInternal(
        alert.spokenMessage,
        settings: settings,
        interrupt: shouldInterrupt,
      );
    } finally {
      _hazardSpeaking = false;
    }
  }

  @override
  Future<void> stopSpeaking() async {
    _hazardSpeaking = false;
    try {
      await _tts.stop();
    } catch (_) {}
  }

  @override
  Future<bool> startListening({
    required VoiceLanguage language,
    required void Function(String partial) onPartial,
    required void Function(String finalText) onFinal,
    required void Function(String error) onError,
  }) async {
    try {
      await stopSpeaking();
      if (!_sttInitialized) {
        _sttInitialized = await _stt.initialize(
          onError: (err) => onError(err.errorMsg),
          onStatus: (status) {
            if ((status == 'done' || status == 'notListening') &&
                !_deliveredFinal &&
                _latestWords.trim().isNotEmpty) {
              _deliveredFinal = true;
              onFinal(_latestWords.trim());
            }
          },
        );
      }
      if (!_sttInitialized) {
        onError('Speech recognition unavailable on this device.');
        return false;
      }

      _latestWords = '';
      _deliveredFinal = false;

      await _stt.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          partialResults: true,
          localeId: language.localeCode.replaceAll('-', '_'),
          listenFor: const Duration(seconds: 12),
          pauseFor: const Duration(seconds: 3),
        ),
        onResult: (res) {
          _latestWords = res.recognizedWords;
          if (res.finalResult) {
            if (!_deliveredFinal) {
              _deliveredFinal = true;
              onFinal(res.recognizedWords.trim());
            }
          } else {
            onPartial(res.recognizedWords);
          }
        },
      );
      return true;
    } catch (e) {
      debugPrint('STT listen note: $e');
      onError('Could not start microphone.');
      return false;
    }
  }

  @override
  Future<void> stopListening() async {
    try {
      await _stt.stop();
    } catch (_) {}
  }

  @override
  VoiceParseResult parseCommand(
    String rawTranscript, {
    required bool awaitingDestination,
    required String homeDestination,
    required String lastSpokenInstruction,
  }) {
    final cleaned = rawTranscript.trim();
    final lower = cleaned
        .toLowerCase()
        .replaceFirst(RegExp(r'^hey spark[,\s]*'), '')
        .trim();

    if (lower.isEmpty) {
      return const VoiceParseResult(
        outcome: VoiceCommandOutcome.notUnderstood,
        spokenReply: 'I did not hear a command. Please try speaking again.',
      );
    }

    if (lower.contains('high contrast')) {
      return const VoiceParseResult(
        outcome: VoiceCommandOutcome.enableHighContrast,
        spokenReply: 'High contrast mode is now turned on.',
      );
    }

    if (lower.contains('stop assistance') ||
        lower == 'stop' ||
        lower.contains('cancel navigation')) {
      return const VoiceParseResult(
        outcome: VoiceCommandOutcome.stopAssistance,
        spokenReply: 'Stopping active assistance. Returning to Spark home.',
      );
    }

    if (lower.contains('repeat') || lower.contains('last instruction')) {
      return VoiceParseResult(
        outcome: VoiceCommandOutcome.repeatInstruction,
        spokenReply: lastSpokenInstruction,
      );
    }

    if (lower.contains('obstacle') || lower.contains('scan')) {
      return const VoiceParseResult(
        outcome: VoiceCommandOutcome.startObstacleAssistance,
        spokenReply: 'Starting obstacle assistance with live camera detection.',
      );
    }

    if (lower.contains('take me home') || lower == 'home') {
      return VoiceParseResult(
        outcome: VoiceCommandOutcome.confirmNavigation,
        destination: homeDestination,
        spokenReply: 'Your destination is $homeDestination. Shall we start?',
      );
    }

    if (lower.contains('go for a walk') ||
        lower.contains('want to walk') ||
        lower == 'walk') {
      return const VoiceParseResult(
        outcome: VoiceCommandOutcome.askDestination,
        spokenReply: 'Sure! Where would you like to go?',
      );
    }

    if (lower.startsWith('navigate to ') || lower.startsWith('go to ')) {
      final place = cleaned
          .replaceFirst(
            RegExp(
              r'^(hey spark[,\s]*)?(navigate to|go to)\s+',
              caseSensitive: false,
            ),
            '',
          )
          .trim();
      if (place.isNotEmpty) {
        return VoiceParseResult(
          outcome: VoiceCommandOutcome.confirmNavigation,
          destination: place,
          spokenReply: 'Your destination is $place. Shall we start?',
        );
      }
    }

    if (awaitingDestination && lower.length >= 3 && !lower.contains('unknown')) {
      return VoiceParseResult(
        outcome: VoiceCommandOutcome.confirmNavigation,
        destination: cleaned,
        spokenReply: 'Your destination is $cleaned. Shall we start?',
      );
    }

    if (lower.contains('jaipur')) {
      return const VoiceParseResult(
        outcome: VoiceCommandOutcome.confirmNavigation,
        destination: 'Jaipur Railway Station',
        spokenReply:
            'Your destination is Jaipur Railway Station. Shall we start?',
      );
    }

    return const VoiceParseResult(
      outcome: VoiceCommandOutcome.notUnderstood,
      spokenReply:
          'Sorry, I did not catch that. Say "I want to go for a walk" or "Scan surroundings".',
    );
  }
}

/// Deterministic mock voice service for widget tests.
class MockVoiceService extends DeviceVoiceService {
  @override
  Future<void> speakImmediate(
    String text, {
    required AppSettings settings,
  }) async {}

  @override
  Future<void> speakNavigation(
    String text, {
    required AppSettings settings,
  }) async {}

  @override
  Future<void> speakHazardAlert(
    HazardAlert alert, {
    required AppSettings settings,
  }) async {}

  @override
  Future<void> stopSpeaking() async {}

  @override
  Future<bool> startListening({
    required VoiceLanguage language,
    required void Function(String partial) onPartial,
    required void Function(String finalText) onFinal,
    required void Function(String error) onError,
  }) async => false;

  @override
  Future<void> stopListening() async {}
}
