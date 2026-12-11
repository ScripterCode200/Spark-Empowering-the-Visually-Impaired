import '../../vision/models/detected_object.dart';

/// Spoken & haptic alert prioritization required by Section 4.
enum AlertPriority {
  informational(0, 'Informational'),
  caution(1, 'Caution'),
  danger(2, 'Danger');

  const AlertPriority(this.rank, this.label);

  final int rank;
  final String label;
}

/// Actionable hazard produced by [HazardAnalysisService] after multi-frame
/// verification and cooldown filtering.
class HazardAlert {
  const HazardAlert({
    required this.id,
    required this.objectClass,
    required this.region,
    required this.proximity,
    required this.priority,
    required this.confidence,
    required this.spokenMessage,
    required this.displayTitle,
    required this.blocksCentralPath,
    required this.timestamp,
  });

  final String id;
  final String objectClass;
  final VisionRegion region;
  final ProximityBand proximity;
  final AlertPriority priority;
  final double confidence;
  final String spokenMessage;
  final String displayTitle;
  final bool blocksCentralPath;
  final DateTime timestamp;
}

/// Complete per-frame evaluation returned by [HazardAnalysisService].
class HazardEvaluation {
  const HazardEvaluation({
    required this.activeHazards,
    required this.alertToAnnounce,
    required this.leftRegionHasObstacle,
    required this.rightRegionHasObstacle,
  });

  final List<HazardAlert> activeHazards;
  final HazardAlert? alertToAnnounce;
  final bool leftRegionHasObstacle;
  final bool rightRegionHasObstacle;

  HazardAlert? get highestHazard =>
      activeHazards.isEmpty ? null : activeHazards.first;
}
