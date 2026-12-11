# Spark — AI Assistive Navigation App

Spark is a smartphone-only Flutter assistive mobility prototype for blind and visually impaired users, combining real-time on-device computer vision (YOLOv8n TFLite) with GPS outdoor walking navigation and spoken + haptic feedback.

> **Safety Notice:** Spark is an assistive prototype, not a certified replacement for a white cane or guide dog. Walking route sidewalk and crossing accessibility information may be incomplete.

## Architecture

- `lib/src/core/` — Configuration constants (`app_config.dart`), accessibility models, Material 3 themes (`Light`, `Dark`, `High Contrast`), and runtime permissions (`permission_handler`).
- `lib/src/features/vision/` — `CameraService` (`camera` live rear stream throttled to ~5 FPS), `ObjectDetectionService` with adapter pattern (`YoloTfliteAdapter` running YOLOv8n in a background `Isolate` via `tflite_flutter`, plus `PotholeModelAdapter` slot), and `DepthEstimationService` interface.
- `lib/src/features/hazard_detection/` — `HazardAnalysisService` evaluating object class, confidence, Left/Centre/Right region, central walking path overlap, multi-frame persistence, approximate proximity bands, and per-class cooldowns.
- `lib/src/features/navigation/` — `LocationService` (`geolocator`), `RouteService` (`HybridWalkingRouteService` supporting Google Routes API v2 + keyless OpenStreetMap Nominatim / OSRM foot routing), and `DestinationScreen` (Google Map or OpenStreetMap `flutter_map`).
- `lib/src/features/voice/` — `VoiceService` (`flutter_tts` with danger-priority speech interruption, `speech_to_text`, and `"Hey Spark"` interaction states).
- `lib/src/features/coordinator/` — Riverpod `AssistanceCoordinator` synchronizing Navigation + Vision + Voice + Haptics.

## Models & Assets

- **General Object Detection (bundled):** `assets/models/yolov8n_float16.tflite` (6.14 MB) + `assets/models/coco_labels.txt` (80 COCO classes: person, car, motorcycle, bicycle, bus, truck, chair, bench, stop sign, traffic light, etc.).
- **Pothole Detection (optional custom adapter):** Place a pothole-trained YOLOv8 TFLite file at `assets/models/pothole_yolov8n.tflite` and add it to `pubspec.yaml`. Without this model file, `PotholeModelAdapter` honestly reports unavailable and never fakes pothole detections.
- **App Logo / Icons:** Derived from `App favicon.png` (`assets/images/spark_logo.png`, Android `mipmap-*`, and `web/`).

## Google Maps & Routes API Setup (Optional)

Without an API key, Spark automatically uses OpenStreetMap Nominatim + OSRM Foot Routing + `flutter_map`.

To enable Google Maps & Google Routes API v2:
```bash
flutter run -d <device_id> \
  --dart-define=GOOGLE_MAPS_API_KEY=YOUR_API_KEY \
  --android-project-arg GOOGLE_MAPS_API_KEY=YOUR_API_KEY
```

## Android Permissions

Configured in `android/app/src/main/AndroidManifest.xml` and explained individually during Initial Setup:
- `CAMERA` — Live rear-camera frame stream during Assistance Mode.
- `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` — GPS position and walking navigation progress.
- `RECORD_AUDIO` — Push-to-talk commands and destination speech input.
- `POST_NOTIFICATIONS` / `VIBRATE` / `INTERNET` — Foreground status, haptic alerts, and route lookup.
