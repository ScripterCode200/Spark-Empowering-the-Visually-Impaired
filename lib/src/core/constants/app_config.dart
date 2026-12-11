/// Compile-time and runtime configuration constants for Spark.
class AppConfig {
  const AppConfig._();

  static const String appName = 'Spark';
  static const String wakePhrase = 'Hey Spark';

  /// Optional Google Maps Platform API key supplied via:
  /// `--dart-define=GOOGLE_MAPS_API_KEY=your_key`
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
  );

  static bool get hasGoogleMapsKey => googleMapsApiKey.trim().isNotEmpty;

  static const String yoloModelAsset = 'assets/models/yolov8n_float16.tflite';
  static const String cocoLabelsAsset = 'assets/models/coco_labels.txt';
  static const String potholeModelAsset =
      'assets/models/pothole_yolov8n.tflite';

  static const double defaultTargetFps = 5.0;
  static const int alertCooldownSeconds = 5;
  static const double offRouteThresholdMeters = 38.0;
  static const double stepAdvanceRadiusMeters = 18.0;
  static const double arrivalRadiusMeters = 20.0;

  static const String accessibilityDisclaimer =
      'Spark is an assistive prototype, not a certified replacement for a white cane or guide dog. Walking route sidewalk and accessibility information may be incomplete.';
}
