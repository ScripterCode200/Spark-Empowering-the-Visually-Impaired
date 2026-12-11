import 'dart:math' as math;

/// Lightweight coordinate value object independent of map vendor SDKs.
class LatLngPoint {
  const LatLngPoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  /// Great-circle Haversine distance in metres.
  double distanceMetersTo(LatLngPoint other) {
    const earthRadiusM = 6371000.0;
    final dLat = _toRad(other.latitude - latitude);
    final dLon = _toRad(other.longitude - longitude);
    final lat1 = _toRad(latitude);
    final lat2 = _toRad(other.latitude);

    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusM * c;
  }

  double _toRad(double deg) => deg * math.pi / 180.0;
}

/// Snapshot of device GPS state.
class LocationSnapshot {
  const LocationSnapshot({
    this.point,
    this.accuracyMeters,
    this.speedMps,
    required this.statusLabel,
    required this.hasFix,
  });

  final LatLngPoint? point;
  final double? accuracyMeters;
  final double? speedMps;
  final String statusLabel;
  final bool hasFix;

  String get formattedCoordinates {
    if (!hasFix || point == null) return statusLabel;
    final acc = accuracyMeters?.round();
    return '${point!.latitude.toStringAsFixed(5)}, '
        '${point!.longitude.toStringAsFixed(5)}'
        '${acc != null ? " (±$acc m)" : ""}';
  }
}

/// Single turn-by-turn pedestrian walking step.
class WalkingStep {
  const WalkingStep({
    required this.instruction,
    required this.distanceMeters,
    required this.endPoint,
    this.maneuverType = 'straight',
  });

  final String instruction;
  final double distanceMeters;
  final LatLngPoint endPoint;
  final String maneuverType;

  String get spokenSummary {
    final rounded = distanceMeters.round();
    if (rounded >= 1000) {
      final km = (distanceMeters / 1000).toStringAsFixed(1);
      return '$instruction for $km kilometres.';
    }
    if (rounded >= 10) {
      return '$instruction in $rounded metres.';
    }
    return instruction;
  }
}

/// Complete walking route returned by Google Routes API or OSRM fallback.
class WalkingRoute {
  const WalkingRoute({
    required this.destinationLabel,
    required this.destinationPoint,
    required this.totalDistanceMeters,
    required this.totalDurationSeconds,
    required this.steps,
    required this.polyline,
    required this.providerName,
    required this.accessibilityNotice,
  });

  final String destinationLabel;
  final LatLngPoint destinationPoint;
  final double totalDistanceMeters;
  final int totalDurationSeconds;
  final List<WalkingStep> steps;
  final List<LatLngPoint> polyline;
  final String providerName;
  final String accessibilityNotice;

  String get formattedDistance {
    if (totalDistanceMeters >= 1000) {
      return '${(totalDistanceMeters / 1000).toStringAsFixed(2)} km';
    }
    return '${totalDistanceMeters.round()} m';
  }

  String get formattedDuration {
    final mins = (totalDurationSeconds / 60).ceil();
    return '$mins min walk';
  }
}
