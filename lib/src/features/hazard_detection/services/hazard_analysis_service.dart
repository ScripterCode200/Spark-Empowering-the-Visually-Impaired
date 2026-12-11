import '../../../core/constants/app_config.dart';
import '../../vision/models/detected_object.dart';
import '../../vision/services/depth_estimation_service.dart';
import '../models/hazard_alert.dart';

/// Evaluates raw object detections for collision risk, central path obstruction,
/// multi-frame persistence, approximate proximity, and alert cooldowns.
class HazardAnalysisService {
  HazardAnalysisService({
    DepthEstimationService? depthService,
    this.cooldown = const Duration(seconds: AppConfig.alertCooldownSeconds),
  }) : _depthService = depthService ?? UnavailableDepthEstimationService();

  final DepthEstimationService _depthService;
  final Duration cooldown;

  bool get hasReliableDepth => _depthService.isAvailable;

  /// Sliding window of class+region keys across recent frames for persistence.
  final List<Set<String>> _frameHistory = [];
  final Map<String, DateTime> _lastAnnouncedAt = {};

  static const Set<String> _highRiskVehicles = {
    'car',
    'bus',
    'truck',
    'motorcycle',
    'bicycle',
    'train',
  };

  static const Set<String> _surfaceHazards = {
    'pothole',
    'stairs',
    'step',
  };

  static const Set<String> _navigationObstacles = {
    'person',
    'car',
    'bus',
    'truck',
    'motorcycle',
    'bicycle',
    'traffic light',
    'fire hydrant',
    'stop sign',
    'bench',
    'chair',
    'couch',
    'potted plant',
    'dining table',
    'suitcase',
    'backpack',
    'dog',
    'door',
    'pole',
    'wall',
    'pothole',
    'stairs',
    'step',
  };

  void reset() {
    _frameHistory.clear();
    _lastAnnouncedAt.clear();
  }

  /// Evaluates [detections] from the current frame. Never invents exact
  /// distances when [_depthService.isAvailable] is false, and never recommends
  /// moving left/right unless the target side is verified free of objects.
  HazardEvaluation evaluateFrame(
    List<DetectedObject> detections, {
    required double minConfidence,
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();

    final relevant = detections
        .where(
          (d) =>
              d.confidence >= minConfidence &&
              _navigationObstacles.contains(d.className.toLowerCase()),
        )
        .toList(growable: false);

    final currentKeys = <String>{
      for (final d in relevant) _key(d.className, d.region),
    };
    _frameHistory.add(currentKeys);
    if (_frameHistory.length > 4) {
      _frameHistory.removeAt(0);
    }

    final leftHasObstacle = relevant.any(
      (d) => d.region == VisionRegion.left || d.box.left < 0.30,
    );
    final rightHasObstacle = relevant.any(
      (d) => d.region == VisionRegion.right || d.box.right > 0.70,
    );

    final hazards = <HazardAlert>[];

    for (final det in relevant) {
      final cls = det.className.toLowerCase();
      final key = _key(cls, det.region);
      final occurrences = _frameHistory.where((s) => s.contains(key)).length;

      final blocksCenter =
          det.box.right > 0.28 &&
          det.box.left < 0.72 &&
          det.box.bottom > 0.38;

      final proximity = _estimateProximity(det.box);
      final priority = _classifyPriority(
        cls: cls,
        proximity: proximity,
        blocksCenter: blocksCenter,
      );

      // Require multi-frame confirmation (>= 2 of last 4 frames) unless an
      // immediate high-confidence Danger hazard appears in front.
      final immediateDanger =
          priority == AlertPriority.danger && det.confidence >= 0.55;
      if (occurrences < 2 && !immediateDanger) {
        continue;
      }

      hazards.add(
        HazardAlert(
          id: key,
          objectClass: cls,
          region: det.region,
          proximity: proximity,
          priority: priority,
          confidence: det.confidence,
          spokenMessage: _buildSpokenMessage(
            cls: cls,
            region: det.region,
            proximity: proximity,
            priority: priority,
            blocksCenter: blocksCenter,
          ),
          displayTitle:
              '${_capitalize(cls)} ${det.region.phrase} (${proximity.phrase})',
          blocksCentralPath: blocksCenter,
          timestamp: timestamp,
        ),
      );
    }

    hazards.sort((a, b) {
      final byPriority = b.priority.rank.compareTo(a.priority.rank);
      if (byPriority != 0) return byPriority;
      return b.confidence.compareTo(a.confidence);
    });

    HazardAlert? announce;
    for (final hazard in hazards) {
      final last = _lastAnnouncedAt[hazard.id];
      final effectiveCooldown = hazard.priority == AlertPriority.danger
          ? const Duration(seconds: 3)
          : cooldown;
      if (last == null || timestamp.difference(last) >= effectiveCooldown) {
        _lastAnnouncedAt[hazard.id] = timestamp;
        announce = hazard;
        break;
      }
    }

    return HazardEvaluation(
      activeHazards: hazards,
      alertToAnnounce: announce,
      leftRegionHasObstacle: leftHasObstacle,
      rightRegionHasObstacle: rightHasObstacle,
    );
  }

  ProximityBand _estimateProximity(NormalizedBox box) {
    final area = box.area;
    final height = box.height;
    if (area >= 0.22 || height >= 0.52 || box.bottom >= 0.90) {
      return ProximityBand.veryClose;
    }
    if (area >= 0.08 || height >= 0.30 || box.bottom >= 0.72) {
      return ProximityBand.near;
    }
    return ProximityBand.ahead;
  }

  AlertPriority _classifyPriority({
    required String cls,
    required ProximityBand proximity,
    required bool blocksCenter,
  }) {
    if (_surfaceHazards.contains(cls)) {
      return AlertPriority.danger;
    }
    if (_highRiskVehicles.contains(cls) &&
        (blocksCenter || proximity != ProximityBand.ahead)) {
      return AlertPriority.danger;
    }
    if (blocksCenter && proximity == ProximityBand.veryClose) {
      return AlertPriority.danger;
    }
    if (blocksCenter || proximity != ProximityBand.ahead) {
      return AlertPriority.caution;
    }
    return AlertPriority.informational;
  }

  String _buildSpokenMessage({
    required String cls,
    required VisionRegion region,
    required ProximityBand proximity,
    required AlertPriority priority,
    required bool blocksCenter,
  }) {
    final label = _capitalize(cls);
    if (_surfaceHazards.contains(cls)) {
      return 'Warning! $label detected ${region.phrase}.';
    }
    if (priority == AlertPriority.danger && blocksCenter) {
      return 'Warning! $label ${proximity.phrase} in front.';
    }
    if (region == VisionRegion.centre && blocksCenter) {
      return '$label detected in front.';
    }
    return '$label detected ${region.phrase}.';
  }

  String _key(String cls, VisionRegion region) => '$cls:${region.name}';

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }
}
