import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:spark/src/app.dart';
import 'package:spark/src/core/accessibility/accessibility_models.dart';
import 'package:spark/src/core/permissions/permission_service.dart';
import 'package:spark/src/features/coordinator/assistance_coordinator.dart';
import 'package:spark/src/features/hazard_detection/models/hazard_alert.dart';
import 'package:spark/src/features/hazard_detection/services/hazard_analysis_service.dart';
import 'package:spark/src/features/navigation/services/location_service.dart';
import 'package:spark/src/features/navigation/services/route_service.dart';
import 'package:spark/src/features/vision/models/detected_object.dart';
import 'package:spark/src/features/vision/services/camera_service.dart';
import 'package:spark/src/features/vision/services/object_detection_service.dart';
import 'package:spark/src/features/voice/services/voice_service.dart';
import 'package:spark/src/shared/services/haptic_service.dart';
import 'package:spark/src/shared/widgets/spark_action_button.dart';

class _MockCameraService extends CameraService {
  @override
  Future<bool> initializeRearCamera() async => false;

  @override
  Future<bool> startFrameStream({
    required double targetFps,
    required Future<void> Function(CameraImage image, int sensorOrientation)
    onFrame,
  }) async => false;

  @override
  Future<void> stopFrameStream() async {}

  @override
  Future<void> dispose() async {}
}

class _MockObjectDetectionService extends ObjectDetectionService {
  _MockObjectDetectionService() : super(adapters: const []);

  @override
  Future<void> initialize() async {}
}

AssistanceCoordinator _makeTestCoordinator() {
  final coordinator = AssistanceCoordinator(
    cameraService: _MockCameraService(),
    detectionService: _MockObjectDetectionService(),
    locationService: SimulatedLocationService(),
    routeService: MockWalkingRouteService(),
    voiceService: MockVoiceService(),
    hapticService: NoopHapticService(),
    permissionService: MockPermissionService(),
  );
  return coordinator;
}

Widget _buildTestApp({bool startAtHome = false}) {
  return ProviderScope(
    overrides: [
      assistanceCoordinatorProvider.overrideWith(() {
        final c = _makeTestCoordinator();
        Future.microtask(() => c.setReduceMotion(true));
        return c;
      }),
    ],
    child: SparkApp(startAtHome: startAtHome),
  );
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  group('HazardAnalysisService', () {
    test('enforces multi-frame persistence, regions, cooldown, and no fake metres', () {
      final service = HazardAnalysisService(
        cooldown: const Duration(seconds: 5),
      );
      const personAhead = DetectedObject(
        className: 'person',
        confidence: 0.78,
        box: NormalizedBox(left: 0.40, top: 0.35, right: 0.60, bottom: 0.80),
        region: VisionRegion.centre,
        sourceAdapterId: 'yolov8n_coco',
      );

      final t0 = DateTime(2026, 12, 11, 12, 0, 0);
      // Frame 1: not yet confirmed across multiple frames.
      final eval1 = service.evaluateFrame(
        [personAhead],
        minConfidence: 0.4,
        now: t0,
      );
      expect(eval1.alertToAnnounce, isNull);

      // Frame 2: confirmed across 2 frames -> announces without inventing metres.
      final eval2 = service.evaluateFrame(
        [personAhead],
        minConfidence: 0.4,
        now: t0.add(const Duration(milliseconds: 250)),
      );
      expect(eval2.alertToAnnounce, isNotNull);
      expect(eval2.alertToAnnounce!.spokenMessage, 'Person detected in front.');
      expect(eval2.alertToAnnounce!.spokenMessage.contains('metre'), isFalse);

      // Frame 3 within cooldown: suppressed.
      final eval3 = service.evaluateFrame(
        [personAhead],
        minConfidence: 0.4,
        now: t0.add(const Duration(seconds: 1)),
      );
      expect(eval3.alertToAnnounce, isNull);

      // Immediate Danger for close central car.
      const closeCar = DetectedObject(
        className: 'car',
        confidence: 0.88,
        box: NormalizedBox(left: 0.25, top: 0.35, right: 0.78, bottom: 0.92),
        region: VisionRegion.centre,
        sourceAdapterId: 'yolov8n_coco',
      );
      final evalCar = service.evaluateFrame(
        [closeCar],
        minConfidence: 0.4,
        now: t0.add(const Duration(seconds: 2)),
      );
      expect(evalCar.alertToAnnounce, isNotNull);
      expect(evalCar.alertToAnnounce!.priority, AlertPriority.danger);
      expect(
        evalCar.alertToAnnounce!.spokenMessage,
        contains('Warning! Car very close in front.'),
      );
    });
  });

  testWidgets('Onboarding walks through Setup Wizard to Home Screen', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    await tester.pumpWidget(_buildTestApp());
    await tester.pump();

    expect(find.text('Walk with calm, spoken confidence.'), findsOneWidget);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(find.text('Initial Setup (1/7)'), findsOneWidget);
    expect(find.text('Camera Access'), findsOneWidget);

    await tester.ensureVisible(find.text('Allow Camera Access'));
    await tester.tap(find.text('Allow Camera Access'));
    await tester.pumpAndSettle();
    expect(find.text('Status: Allowed'), findsOneWidget);

    for (var i = 0; i < 6; i++) {
      await tester.ensureVisible(find.text('Continue'));
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
    }

    await tester.ensureVisible(find.text('Finish Setup & Open Spark'));
    await tester.tap(find.text('Finish Setup & Open Spark'));
    await tester.pumpAndSettle();

    expect(find.text("Hello, I'm Spark."), findsOneWidget);
    expect(find.text('Start Assistance'), findsOneWidget);
    expect(find.text('Navigate to Destination'), findsOneWidget);
    expect(find.text('Scan Surroundings'), findsOneWidget);
  });

  testWidgets('Home buttons enforce >= 64dp touch target', (tester) async {
    _setPhoneViewport(tester);
    await tester.pumpWidget(_buildTestApp(startAtHome: true));
    await tester.pumpAndSettle();

    final buttonFinder = find.byType(SparkActionButton);
    expect(buttonFinder, findsAtLeastNWidgets(5));
    for (final element in buttonFinder.evaluate()) {
      expect(element.size!.height, greaterThanOrEqualTo(64.0));
    }
  });

  testWidgets('Voice conversation routes to Jaipur Railway Station and opens Active Assistance', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    await tester.pumpWidget(_buildTestApp(startAtHome: true));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Speak to Spark microphone button'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('"I want to go for a walk."'));
    await tester.tap(find.text('"I want to go for a walk."'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Sure! Where would you like to go?'), findsOneWidget);

    await tester.ensureVisible(find.text('"Jaipur Railway Station"'));
    await tester.tap(find.text('"Jaipur Railway Station"'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(
      find.text('Your destination is Jaipur Railway Station. Shall we start?'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Route to Jaipur Railway Station'));
    await tester.tap(find.text('Route to Jaipur Railway Station'));
    await tester.pumpAndSettle();

    expect(find.text('Navigate to Destination'), findsOneWidget);
    expect(find.text('Start Navigation & AI Vision'), findsOneWidget);

    await tester.ensureVisible(find.text('Start Navigation & AI Vision'));
    await tester.tap(find.text('Start Navigation & AI Vision'));
    await tester.pumpAndSettle();

    expect(find.text('Assistance Active'), findsOneWidget);
    expect(find.text('Stop Assistance'), findsOneWidget);
  });

  testWidgets('Settings updates Theme and Detection Sensitivity', (
    tester,
  ) async {
    _setPhoneViewport(tester);
    await tester.pumpWidget(_buildTestApp(startAtHome: true));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Settings'));
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('High Contrast'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text(DetectionSensitivity.sensitive.label));
    await tester.tap(find.text(DetectionSensitivity.sensitive.label));
    await tester.pumpAndSettle();
  });
}
