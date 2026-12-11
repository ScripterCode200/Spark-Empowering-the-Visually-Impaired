import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';

import '../../core/accessibility/accessibility_models.dart';
import '../../features/hazard_detection/models/hazard_alert.dart';

/// Tactile feedback interface supporting distinct patterns per alert priority.
abstract class HapticService {
  Future<void> confirm(VibrationLevel level);
  Future<void> triggerForPriority(
    AlertPriority priority,
    VibrationLevel level,
  );
}

/// Uses Flutter's built-in [HapticFeedback] API alongside Android [Vibration]
/// patterns so every alert level feels distinct on physical hardware.
class DeviceHapticService implements HapticService {
  Future<void> _pulse({
    required Future<void> Function() flutterFeedback,
    required int durationMs,
    List<int>? pattern,
  }) async {
    await flutterFeedback();
    try {
      final hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        if (pattern != null) {
          await Vibration.vibrate(pattern: pattern);
        } else {
          await Vibration.vibrate(duration: durationMs);
        }
      }
    } catch (e) {
      debugPrint('Vibration note: $e');
    }
  }

  @override
  Future<void> confirm(VibrationLevel level) async {
    if (level == VibrationLevel.off) return;
    await _pulse(
      flutterFeedback: HapticFeedback.selectionClick,
      durationMs: level == VibrationLevel.strong ? 95 : 55,
    );
  }

  @override
  Future<void> triggerForPriority(
    AlertPriority priority,
    VibrationLevel level,
  ) async {
    if (level == VibrationLevel.off) return;
    switch (priority) {
      case AlertPriority.informational:
        await _pulse(
          flutterFeedback: HapticFeedback.lightImpact,
          durationMs: level == VibrationLevel.strong ? 80 : 45,
        );
      case AlertPriority.caution:
        await _pulse(
          flutterFeedback: HapticFeedback.mediumImpact,
          durationMs: 160,
          pattern: level == VibrationLevel.strong
              ? const [0, 170, 90, 170]
              : const [0, 110, 80, 110],
        );
      case AlertPriority.danger:
        await _pulse(
          flutterFeedback: HapticFeedback.heavyImpact,
          durationMs: 260,
          pattern: level == VibrationLevel.strong
              ? const [0, 260, 95, 260, 95, 280]
              : const [0, 180, 90, 180],
        );
    }
  }
}

/// Deterministic no-op haptics for automated tests.
class NoopHapticService implements HapticService {
  @override
  Future<void> confirm(VibrationLevel level) async {}

  @override
  Future<void> triggerForPriority(
    AlertPriority priority,
    VibrationLevel level,
  ) async {}
}
