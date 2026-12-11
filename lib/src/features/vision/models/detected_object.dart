import 'dart:ui';

/// Left / Centre / Right horizontal regions of the user's forward view.
enum VisionRegion {
  left('on your left'),
  centre('ahead'),
  right('on your right');

  const VisionRegion(this.phrase);

  final String phrase;

  static VisionRegion fromCenterX(double centerX) {
    if (centerX < 0.35) return VisionRegion.left;
    if (centerX > 0.65) return VisionRegion.right;
    return VisionRegion.centre;
  }
}

/// Approximate proximity band inferred from bounding-box coverage when
/// dedicated depth hardware/models are unavailable (never invented metres).
enum ProximityBand {
  veryClose('very close'),
  near('nearby'),
  ahead('ahead');

  const ProximityBand(this.phrase);

  final String phrase;
}

/// Normalized [0..1] bounding box in upright portrait image coordinates.
class NormalizedBox {
  const NormalizedBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => (right - left).clamp(0.0, 1.0);
  double get height => (bottom - top).clamp(0.0, 1.0);
  double get centerX => ((left + right) / 2).clamp(0.0, 1.0);
  double get centerY => ((top + bottom) / 2).clamp(0.0, 1.0);
  double get area => width * height;

  Rect toRect(Size canvasSize) {
    return Rect.fromLTRB(
      left * canvasSize.width,
      top * canvasSize.height,
      right * canvasSize.width,
      bottom * canvasSize.height,
    );
  }
}

/// Single object detection output from an [ObjectDetectionAdapter].
class DetectedObject {
  const DetectedObject({
    required this.className,
    required this.confidence,
    required this.box,
    required this.region,
    required this.sourceAdapterId,
  });

  final String className;
  final double confidence;
  final NormalizedBox box;
  final VisionRegion region;
  final String sourceAdapterId;
}

/// Availability and diagnostic metadata for a loaded AI vision adapter.
class VisionAdapterStatus {
  const VisionAdapterStatus({
    required this.adapterId,
    required this.displayName,
    required this.isAvailable,
    required this.statusMessage,
  });

  final String adapterId;
  final String displayName;
  final bool isAvailable;
  final String statusMessage;
}
