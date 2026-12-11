import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/accessibility/accessibility_models.dart';
import '../../core/constants/app_config.dart';
import '../../core/permissions/permission_service.dart';
import '../../core/theme/spark_theme.dart';
import '../../shared/services/haptic_service.dart';
import '../hazard_detection/models/hazard_alert.dart';
import '../hazard_detection/services/hazard_analysis_service.dart';
import '../navigation/models/navigation_models.dart';
import '../navigation/services/location_service.dart';
import '../navigation/services/route_service.dart';
import '../vision/models/detected_object.dart';
import '../vision/services/camera_service.dart';
import '../vision/services/depth_estimation_service.dart';
import '../vision/services/object_detection_service.dart';
import '../voice/services/voice_service.dart';

enum AssistanceMode { idle, scanSurroundings, walkingNavigation }

/// Immutable state snapshot exposed by [AssistanceCoordinator] via Riverpod.
class AssistanceState {
  const AssistanceState({
    required this.settings,
    required this.permissions,
    required this.mode,
    required this.cameraReady,
    required this.cameraError,
    required this.adapterStatuses,
    required this.depthStatusLabel,
    required this.detections,
    required this.activeHazards,
    required this.lastHazardAlert,
    required this.lastSpokenText,
    required this.isSpeaking,
    required this.locationSnapshot,
    required this.plannedRoute,
    required this.activeRoute,
    required this.currentStepIndex,
    required this.isCalculatingRoute,
    required this.routeError,
    required this.hasArrived,
    required this.voiceState,
    required this.transcript,
    required this.recognizedPreview,
    required this.pendingDestination,
    required this.awaitingDestination,
    required this.isMicListening,
    required this.micFeedbackMessage,
    required this.inferenceMs,
  });

  final AppSettings settings;
  final Map<SparkPermissionType, SparkPermissionState> permissions;
  final AssistanceMode mode;
  final bool cameraReady;
  final String? cameraError;
  final List<VisionAdapterStatus> adapterStatuses;
  final String depthStatusLabel;
  final List<DetectedObject> detections;
  final List<HazardAlert> activeHazards;
  final HazardAlert? lastHazardAlert;
  final String lastSpokenText;
  final bool isSpeaking;
  final LocationSnapshot locationSnapshot;
  final WalkingRoute? plannedRoute;
  final WalkingRoute? activeRoute;
  final int currentStepIndex;
  final bool isCalculatingRoute;
  final String? routeError;
  final bool hasArrived;
  final VoiceInteractionState voiceState;
  final List<VoiceTurn> transcript;
  final String recognizedPreview;
  final String? pendingDestination;
  final bool awaitingDestination;
  final bool isMicListening;
  final String micFeedbackMessage;
  final int inferenceMs;

  bool get isAssistanceActive => mode != AssistanceMode.idle;

  WalkingStep? get currentStep {
    final route = activeRoute;
    if (route == null || route.steps.isEmpty) return null;
    final idx = currentStepIndex.clamp(0, route.steps.length - 1);
    return route.steps[idx];
  }

  SparkPermissionState permissionState(SparkPermissionType type) =>
      permissions[type] ?? SparkPermissionState.notAsked;

  AssistanceState copyWith({
    AppSettings? settings,
    Map<SparkPermissionType, SparkPermissionState>? permissions,
    AssistanceMode? mode,
    bool? cameraReady,
    String? cameraError,
    bool clearCameraError = false,
    List<VisionAdapterStatus>? adapterStatuses,
    String? depthStatusLabel,
    List<DetectedObject>? detections,
    List<HazardAlert>? activeHazards,
    HazardAlert? lastHazardAlert,
    bool clearLastHazard = false,
    String? lastSpokenText,
    bool? isSpeaking,
    LocationSnapshot? locationSnapshot,
    WalkingRoute? plannedRoute,
    bool clearPlannedRoute = false,
    WalkingRoute? activeRoute,
    bool clearActiveRoute = false,
    int? currentStepIndex,
    bool? isCalculatingRoute,
    String? routeError,
    bool clearRouteError = false,
    bool? hasArrived,
    VoiceInteractionState? voiceState,
    List<VoiceTurn>? transcript,
    String? recognizedPreview,
    String? pendingDestination,
    bool clearPendingDestination = false,
    bool? awaitingDestination,
    bool? isMicListening,
    String? micFeedbackMessage,
    int? inferenceMs,
  }) {
    return AssistanceState(
      settings: settings ?? this.settings,
      permissions: permissions ?? this.permissions,
      mode: mode ?? this.mode,
      cameraReady: cameraReady ?? this.cameraReady,
      cameraError: clearCameraError ? null : (cameraError ?? this.cameraError),
      adapterStatuses: adapterStatuses ?? this.adapterStatuses,
      depthStatusLabel: depthStatusLabel ?? this.depthStatusLabel,
      detections: detections ?? this.detections,
      activeHazards: activeHazards ?? this.activeHazards,
      lastHazardAlert: clearLastHazard
          ? null
          : (lastHazardAlert ?? this.lastHazardAlert),
      lastSpokenText: lastSpokenText ?? this.lastSpokenText,
      isSpeaking: isSpeaking ?? this.isSpeaking,
      locationSnapshot: locationSnapshot ?? this.locationSnapshot,
      plannedRoute: clearPlannedRoute
          ? null
          : (plannedRoute ?? this.plannedRoute),
      activeRoute: clearActiveRoute ? null : (activeRoute ?? this.activeRoute),
      currentStepIndex: currentStepIndex ?? this.currentStepIndex,
      isCalculatingRoute: isCalculatingRoute ?? this.isCalculatingRoute,
      routeError: clearRouteError ? null : (routeError ?? this.routeError),
      hasArrived: hasArrived ?? this.hasArrived,
      voiceState: voiceState ?? this.voiceState,
      transcript: transcript ?? this.transcript,
      recognizedPreview: recognizedPreview ?? this.recognizedPreview,
      pendingDestination: clearPendingDestination
          ? null
          : (pendingDestination ?? this.pendingDestination),
      awaitingDestination: awaitingDestination ?? this.awaitingDestination,
      isMicListening: isMicListening ?? this.isMicListening,
      micFeedbackMessage: micFeedbackMessage ?? this.micFeedbackMessage,
      inferenceMs: inferenceMs ?? this.inferenceMs,
    );
  }

  factory AssistanceState.initial() {
    return AssistanceState(
      settings: const AppSettings(),
      permissions: {
        for (final type in SparkPermissionType.values)
          type: SparkPermissionState.notAsked,
      },
      mode: AssistanceMode.idle,
      cameraReady: false,
      cameraError: null,
      adapterStatuses: const [],
      depthStatusLabel: UnavailableDepthEstimationService().statusLabel,
      detections: const [],
      activeHazards: const [],
      lastHazardAlert: null,
      lastSpokenText: 'Ready when you are.',
      isSpeaking: false,
      locationSnapshot: const LocationSnapshot(
        statusLabel: 'Tap Refresh GPS or Start Navigation to locate you',
        hasFix: false,
      ),
      plannedRoute: null,
      activeRoute: null,
      currentStepIndex: 0,
      isCalculatingRoute: false,
      routeError: null,
      hasArrived: false,
      voiceState: VoiceInteractionState.ready,
      transcript: const [],
      recognizedPreview: '',
      pendingDestination: null,
      awaitingDestination: false,
      isMicListening: false,
      micFeedbackMessage: '',
      inferenceMs: 0,
    );
  }
}

/// Coordinates Vision (Camera -> TFLite YOLO -> HazardAnalysis) and Navigation
/// (GPS -> RouteService -> Spoken Turn Progress) with hazard speech priority.
class AssistanceCoordinator extends Notifier<AssistanceState> {
  AssistanceCoordinator({
    CameraService? cameraService,
    ObjectDetectionService? detectionService,
    HazardAnalysisService? hazardService,
    DepthEstimationService? depthService,
    LocationService? locationService,
    RouteService? routeService,
    VoiceService? voiceService,
    HapticService? hapticService,
    PermissionService? permissionService,
    WakeWordService? wakeWordService,
  }) : _cameraService = cameraService ?? CameraService(),
       _detectionService = detectionService ?? ObjectDetectionService(),
       _depthService = depthService ?? UnavailableDepthEstimationService(),
       _hazardService =
           hazardService ??
           HazardAnalysisService(
             depthService: depthService ?? UnavailableDepthEstimationService(),
           ),
       _locationService = locationService ?? DeviceLocationService(),
       _routeService = routeService ?? HybridWalkingRouteService(),
       _voiceService = voiceService ?? DeviceVoiceService(),
       _hapticService = hapticService ?? DeviceHapticService(),
       _permissionService = permissionService ?? DevicePermissionService(),
       _wakeWordService = wakeWordService ?? MilestoneWakeWordService();

  final CameraService _cameraService;
  final ObjectDetectionService _detectionService;
  final DepthEstimationService _depthService;
  final HazardAnalysisService _hazardService;
  final LocationService _locationService;
  final RouteService _routeService;
  final VoiceService _voiceService;
  final HapticService _hapticService;
  final PermissionService _permissionService;
  final WakeWordService _wakeWordService;

  StreamSubscription<LocationSnapshot>? _locationSub;
  bool _isRecalculatingRoute = false;
  int _voiceToken = 0;

  CameraController? get cameraController => _cameraService.controller;

  WakeWordListeningState get wakeWordState => _wakeWordService.resolveState(
    userOptedIn: state.settings.wakeWordOptIn,
    micPermission: state.permissionState(SparkPermissionType.microphone),
  );

  @override
  AssistanceState build() {
    ref.onDispose(() {
      _locationSub?.cancel();
      _cameraService.dispose();
      _detectionService.dispose();
      _voiceService.stopListening();
      _voiceService.stopSpeaking();
    });
    return AssistanceState.initial().copyWith(
      depthStatusLabel: _depthService.statusLabel,
    );
  }

  Future<void> syncDevicePermissions() async {
    final updated = Map<SparkPermissionType, SparkPermissionState>.from(
      state.permissions,
    );
    for (final type in SparkPermissionType.values) {
      final res = await _permissionService.checkPermission(type);
      if (res == SparkPermissionState.granted) {
        updated[type] = res;
      }
    }
    state = state.copyWith(permissions: updated);
  }

  // --- Onboarding, Setup & Settings ---

  void completeOnboarding() {
    state = state.copyWith(
      settings: state.settings.copyWith(onboardingCompleted: true),
    );
  }

  void completeSetup() {
    state = state.copyWith(
      settings: state.settings.copyWith(
        onboardingCompleted: true,
        setupCompleted: true,
      ),
    );
  }

  Future<SparkPermissionState> requestPermission(
    SparkPermissionType type,
  ) async {
    final res = await _permissionService.requestPermission(type);
    final updated = Map<SparkPermissionType, SparkPermissionState>.from(
      state.permissions,
    );
    updated[type] = res;
    state = state.copyWith(permissions: updated);
    if (res == SparkPermissionState.granted) {
      await _hapticService.confirm(state.settings.vibrationLevel);
    }
    return res;
  }

  void skipPermission(SparkPermissionType type) {
    final updated = Map<SparkPermissionType, SparkPermissionState>.from(
      state.permissions,
    );
    updated[type] = SparkPermissionState.denied;
    var settings = state.settings;
    if (type == SparkPermissionType.microphone) {
      settings = settings.copyWith(wakeWordOptIn: false);
    }
    state = state.copyWith(permissions: updated, settings: settings);
  }

  void setThemeVariant(SparkThemeVariant variant) {
    state = state.copyWith(
      settings: state.settings.copyWith(themeVariant: variant),
    );
    _hapticService.confirm(state.settings.vibrationLevel);
  }

  void setTextScaleChoice(TextScaleChoice choice) {
    state = state.copyWith(
      settings: state.settings.copyWith(textScaleChoice: choice),
    );
  }

  void setReduceMotion(bool value) {
    state = state.copyWith(
      settings: state.settings.copyWith(reduceMotion: value),
    );
  }

  void setVoiceLanguage(VoiceLanguage language) {
    state = state.copyWith(
      settings: state.settings.copyWith(voiceLanguage: language),
    );
  }

  void setSpeechSpeed(SpeechSpeed speed) {
    state = state.copyWith(
      settings: state.settings.copyWith(speechSpeed: speed),
    );
  }

  void setAlertVolume(double volume) {
    state = state.copyWith(
      settings: state.settings.copyWith(alertVolume: volume.clamp(0.1, 1.0)),
    );
  }

  void setVibrationLevel(VibrationLevel level) {
    state = state.copyWith(
      settings: state.settings.copyWith(vibrationLevel: level),
    );
    _hapticService.confirm(level);
  }

  void setDetectionSensitivity(DetectionSensitivity sensitivity) {
    state = state.copyWith(
      settings: state.settings.copyWith(detectionSensitivity: sensitivity),
    );
  }

  Future<void> setWakeWordOptIn(bool enabled) async {
    if (enabled &&
        state.permissionState(SparkPermissionType.microphone) !=
            SparkPermissionState.granted) {
      final res = await requestPermission(SparkPermissionType.microphone);
      if (res != SparkPermissionState.granted) {
        state = state.copyWith(
          settings: state.settings.copyWith(wakeWordOptIn: false),
        );
        return;
      }
    }
    state = state.copyWith(
      settings: state.settings.copyWith(wakeWordOptIn: enabled),
    );
    await _hapticService.confirm(state.settings.vibrationLevel);
  }

  void setSpokenConfirmations(bool enabled) {
    state = state.copyWith(
      settings: state.settings.copyWith(spokenConfirmations: enabled),
    );
  }

  void setHomeDestination(String destination) {
    final trimmed = destination.trim();
    if (trimmed.isEmpty) return;
    state = state.copyWith(
      settings: state.settings.copyWith(homeDestination: trimmed),
    );
  }

  Future<void> runVoiceTest() async {
    await _speakImmediate(
      'Hello, I am Spark. Your speech rate is ${state.settings.speechSpeed.label}.',
    );
  }

  Future<void> runVibrationTest() async {
    await _hapticService.triggerForPriority(
      AlertPriority.danger,
      state.settings.vibrationLevel,
    );
  }

  // --- GPS & Route Planning ---

  Future<LocationSnapshot> refreshLocation() async {
    state = state.copyWith(
      locationSnapshot: const LocationSnapshot(
        statusLabel: 'Obtaining current GPS position...',
        hasFix: false,
      ),
    );
    final snap = await _locationService.getCurrentLocation();
    final updatedPerms = Map<SparkPermissionType, SparkPermissionState>.from(
      state.permissions,
    );
    if (snap.hasFix) {
      updatedPerms[SparkPermissionType.location] = SparkPermissionState.granted;
    }
    state = state.copyWith(
      locationSnapshot: snap,
      permissions: updatedPerms,
    );
    return snap;
  }

  Future<WalkingRoute?> planWalkingRoute(String destinationQuery) async {
    state = state.copyWith(
      isCalculatingRoute: true,
      clearRouteError: true,
      clearPlannedRoute: true,
    );

    try {
      var originSnap = state.locationSnapshot;
      if (!originSnap.hasFix || originSnap.point == null) {
        originSnap = await refreshLocation();
      }
      if (!originSnap.hasFix || originSnap.point == null) {
        throw RouteLookupException(originSnap.statusLabel);
      }

      final route = await _routeService.calculateWalkingRoute(
        origin: originSnap.point!,
        destinationQuery: destinationQuery,
      );
      state = state.copyWith(
        plannedRoute: route,
        isCalculatingRoute: false,
      );
      await _speakImmediate(
        'Walking route ready to ${route.destinationLabel}. ${route.formattedDistance}, about ${route.formattedDuration}.',
      );
      return route;
    } catch (e) {
      final msg = e.toString();
      state = state.copyWith(isCalculatingRoute: false, routeError: msg);
      await _speakImmediate(msg);
      return null;
    }
  }

  // --- Simultaneous Vision + Navigation Assistance ---

  Future<void> startScanSurroundings() async {
    await _startAssistanceInternal(
      mode: AssistanceMode.scanSurroundings,
      route: null,
    );
  }

  Future<void> startWalkingNavigation({WalkingRoute? route}) async {
    final targetRoute = route ?? state.plannedRoute;
    await _startAssistanceInternal(
      mode: AssistanceMode.walkingNavigation,
      route: targetRoute,
    );
  }

  Future<void> _startAssistanceInternal({
    required AssistanceMode mode,
    required WalkingRoute? route,
  }) async {
    _hazardService.reset();
    state = state.copyWith(
      mode: mode,
      activeRoute: route,
      clearActiveRoute: route == null,
      currentStepIndex: 0,
      hasArrived: false,
      detections: const [],
      activeHazards: const [],
      clearLastHazard: true,
      clearCameraError: true,
    );

    await _hapticService.confirm(state.settings.vibrationLevel);

    // 1. Start AI Vision pipeline (Camera + TFLite YOLO + HazardAnalysis)
    await _startVisionPipeline();

    // 2. Start GPS tracking (and spoken route guidance when navigating)
    _startGpsMonitoring();

    if (mode == AssistanceMode.walkingNavigation && route != null) {
      final firstStep = route.steps.isNotEmpty
          ? route.steps.first.spokenSummary
          : 'Starting walking guidance to ${route.destinationLabel}.';
      await _speakNavigation(
        'Assistance active to ${route.destinationLabel}. $firstStep',
      );
    } else if (mode == AssistanceMode.walkingNavigation) {
      await _speakNavigation(
        'Assistance active. Camera obstacle detection and GPS monitoring are running.',
      );
    } else {
      await _speakImmediate(
        'Scan surroundings active. Point your rear camera forward.',
      );
    }
  }

  Future<void> _startVisionPipeline() async {
    final camPerm = await requestPermission(SparkPermissionType.camera);
    if (camPerm != SparkPermissionState.granted) {
      state = state.copyWith(
        cameraReady: false,
        cameraError:
            'Camera permission is required for real-time obstacle detection.',
      );
      return;
    }

    await _detectionService.initialize();
    state = state.copyWith(adapterStatuses: _detectionService.adapterStatuses);

    final camOk = await _cameraService.initializeRearCamera();
    if (!camOk) {
      state = state.copyWith(
        cameraReady: false,
        cameraError: 'Rear camera could not be initialized on this device.',
      );
      return;
    }

    state = state.copyWith(cameraReady: true, clearCameraError: true);

    await _cameraService.startFrameStream(
      targetFps: state.settings.targetInferenceFps,
      onFrame: _handleCameraFrame,
    );
  }

  Future<void> _handleCameraFrame(
    CameraImage image,
    int sensorOrientation,
  ) async {
    if (state.mode == AssistanceMode.idle) return;
    final sw = Stopwatch()..start();

    final detections = await _detectionService.processFrame(
      image,
      sensorOrientation: sensorOrientation,
      confidenceThreshold:
          state.settings.detectionSensitivity.confidenceThreshold,
    );

    sw.stop();
    if (state.mode == AssistanceMode.idle) return;

    final evaluation = _hazardService.evaluateFrame(
      detections,
      minConfidence: state.settings.detectionSensitivity.confidenceThreshold,
    );

    state = state.copyWith(
      detections: detections,
      activeHazards: evaluation.activeHazards,
      lastHazardAlert: evaluation.alertToAnnounce ?? state.lastHazardAlert,
      inferenceMs: sw.elapsedMilliseconds,
    );

    final alert = evaluation.alertToAnnounce;
    if (alert != null) {
      state = state.copyWith(lastSpokenText: alert.spokenMessage);
      // Hazard priority interrupts ordinary navigation speech & triggers distinct haptics.
      await _hapticService.triggerForPriority(
        alert.priority,
        state.settings.vibrationLevel,
      );
      await _voiceService.speakHazardAlert(alert, settings: state.settings);
    }
  }

  void _startGpsMonitoring() {
    _locationSub?.cancel();
    _locationSub = _locationService.watchLocation().listen((snap) {
      state = state.copyWith(locationSnapshot: snap);
      if (state.mode == AssistanceMode.walkingNavigation &&
          state.activeRoute != null &&
          snap.hasFix &&
          snap.point != null) {
        _evaluateRouteProgress(snap.point!);
      }
    });
  }

  Future<void> _evaluateRouteProgress(LatLngPoint currentPos) async {
    final route = state.activeRoute;
    if (route == null || state.hasArrived) return;

    final distToDest = currentPos.distanceMetersTo(route.destinationPoint);
    if (distToDest <= AppConfig.arrivalRadiusMeters) {
      state = state.copyWith(hasArrived: true);
      await _hapticService.triggerForPriority(
        AlertPriority.informational,
        state.settings.vibrationLevel,
      );
      await _speakNavigation('You have reached your destination.');
      return;
    }

    // Advance step when reaching current step's end point.
    final step = state.currentStep;
    if (step != null && state.currentStepIndex < route.steps.length - 1) {
      final distToStep = currentPos.distanceMetersTo(step.endPoint);
      if (distToStep <= AppConfig.stepAdvanceRadiusMeters) {
        final nextIdx = state.currentStepIndex + 1;
        final nextStep = route.steps[nextIdx];
        state = state.copyWith(currentStepIndex: nextIdx);
        await _hapticService.confirm(state.settings.vibrationLevel);
        await _speakNavigation(nextStep.spokenSummary);
        return;
      }
    }

    // Detect departure from walking route and recalculate automatically.
    final offRouteDist = _routeService.minDistanceToRouteMeters(
      currentPos,
      route.polyline,
    );
    if (offRouteDist > AppConfig.offRouteThresholdMeters &&
        !_isRecalculatingRoute) {
      _isRecalculatingRoute = true;
      try {
        await _speakNavigation('Off route. Recalculating walking path.');
        final updated = await _routeService.calculateWalkingRoute(
          origin: currentPos,
          destinationQuery: route.destinationLabel,
          knownDestination: route.destinationPoint,
        );
        if (state.mode == AssistanceMode.walkingNavigation) {
          state = state.copyWith(activeRoute: updated, currentStepIndex: 0);
          if (updated.steps.isNotEmpty) {
            await _speakNavigation(updated.steps.first.spokenSummary);
          }
        }
      } catch (e) {
        debugPrint('Route recalc note: $e');
      } finally {
        _isRecalculatingRoute = false;
      }
    }
  }

  Future<void> repeatLastInstruction() async {
    await _hapticService.confirm(state.settings.vibrationLevel);
    await _speakImmediate(state.lastSpokenText);
  }

  Future<void> stopAssistance() async {
    await _locationSub?.cancel();
    _locationSub = null;
    await _cameraService.stopFrameStream();
    await _voiceService.stopListening();
    await _voiceService.stopSpeaking();
    _hazardService.reset();

    state = state.copyWith(
      mode: AssistanceMode.idle,
      cameraReady: false,
      detections: const [],
      activeHazards: const [],
      clearLastHazard: true,
      clearActiveRoute: true,
      isMicListening: false,
    );
    await _hapticService.confirm(state.settings.vibrationLevel);
  }

  // --- Voice Interaction & Command Handling ---

  void resetVoiceSession() {
    _voiceToken++;
    _voiceService.stopListening();
    state = state.copyWith(
      voiceState: VoiceInteractionState.ready,
      transcript: const [],
      recognizedPreview: '',
      clearPendingDestination: true,
      awaitingDestination: false,
      isMicListening: false,
      micFeedbackMessage: '',
    );
  }

  Future<void> triggerHeySparkWakeWord() async {
    final token = ++_voiceToken;
    await _voiceService.stopListening();
    state = state.copyWith(
      voiceState: VoiceInteractionState.wakeWordDetected,
      transcript: const [VoiceTurn(speaker: VoiceSpeaker.user, text: 'Hey Spark.')],
      recognizedPreview: '',
      clearPendingDestination: true,
      awaitingDestination: false,
      isMicListening: false,
      micFeedbackMessage: '',
    );
    await _hapticService.confirm(state.settings.vibrationLevel);

    const greeting = "I'm listening. What would you like to do?";
    await _speakImmediate(greeting);
    if (token != _voiceToken) return;

    state = state.copyWith(
      voiceState: VoiceInteractionState.listening,
      transcript: [...state.transcript, const VoiceTurn(speaker: VoiceSpeaker.spark, text: greeting)],
    );
  }

  Future<void> startLiveMicrophoneListening() async {
    final token = _voiceToken;
    await _voiceService.stopSpeaking();

    if (state.permissionState(SparkPermissionType.microphone) !=
        SparkPermissionState.granted) {
      final res = await requestPermission(SparkPermissionType.microphone);
      if (res != SparkPermissionState.granted) {
        state = state.copyWith(
          voiceState: VoiceInteractionState.ready,
          isMicListening: false,
          micFeedbackMessage:
              'Microphone permission needed. You can also type or tap a phrase below.',
        );
        return;
      }
    }

    state = state.copyWith(
      voiceState: VoiceInteractionState.listening,
      recognizedPreview: '',
      isMicListening: true,
      micFeedbackMessage: 'Listening on your phone microphone...',
    );
    await _hapticService.confirm(state.settings.vibrationLevel);

    final started = await _voiceService.startListening(
      language: state.settings.voiceLanguage,
      onPartial: (partial) {
        if (token != _voiceToken) return;
        state = state.copyWith(recognizedPreview: partial);
      },
      onFinal: (finalText) {
        if (token != _voiceToken) return;
        state = state.copyWith(isMicListening: false, micFeedbackMessage: '');
        if (finalText.isEmpty) {
          state = state.copyWith(voiceState: VoiceInteractionState.notUnderstood);
        } else {
          submitVoiceCommand(finalText);
        }
      },
      onError: (err) {
        if (token != _voiceToken) return;
        state = state.copyWith(
          isMicListening: false,
          micFeedbackMessage: 'Mic status: $err',
          voiceState: state.recognizedPreview.isEmpty
              ? VoiceInteractionState.notUnderstood
              : state.voiceState,
        );
      },
    );

    if (!started && token == _voiceToken) {
      state = state.copyWith(isMicListening: false);
    }
  }

  Future<void> stopLiveMicrophoneListening() async {
    await _voiceService.stopListening();
    state = state.copyWith(isMicListening: false, micFeedbackMessage: '');
  }

  Future<VoiceCommandOutcome> submitVoiceCommand(String rawText) async {
    final token = ++_voiceToken;
    await _voiceService.stopListening();
    final clean = rawText.trim();

    final updatedTranscript = [
      ...state.transcript,
      if (clean.isNotEmpty) VoiceTurn(speaker: VoiceSpeaker.user, text: clean),
    ];

    state = state.copyWith(
      isMicListening: false,
      micFeedbackMessage: '',
      recognizedPreview: clean,
      voiceState: VoiceInteractionState.processing,
      transcript: updatedTranscript,
    );

    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (token != _voiceToken) return VoiceCommandOutcome.notUnderstood;

    final result = _voiceService.parseCommand(
      clean,
      awaitingDestination: state.awaitingDestination,
      homeDestination: state.settings.homeDestination,
      lastSpokenInstruction: state.lastSpokenText,
    );

    final withReply = [
      ...state.transcript,
      VoiceTurn(speaker: VoiceSpeaker.spark, text: result.spokenReply),
    ];

    switch (result.outcome) {
      case VoiceCommandOutcome.askDestination:
        state = state.copyWith(
          transcript: withReply,
          awaitingDestination: true,
          clearPendingDestination: true,
          voiceState: VoiceInteractionState.listening,
        );
      case VoiceCommandOutcome.confirmNavigation:
        state = state.copyWith(
          transcript: withReply,
          awaitingDestination: false,
          pendingDestination: result.destination ?? 'Jaipur Railway Station',
          voiceState: VoiceInteractionState.confirmingDestination,
        );
      case VoiceCommandOutcome.enableHighContrast:
        state = state.copyWith(
          transcript: withReply,
          settings: state.settings.copyWith(
            themeVariant: SparkThemeVariant.highContrast,
          ),
          voiceState: VoiceInteractionState.completed,
        );
      case VoiceCommandOutcome.startObstacleAssistance:
        state = state.copyWith(
          transcript: withReply,
          voiceState: VoiceInteractionState.completed,
        );
      case VoiceCommandOutcome.startFreeWalk:
        state = state.copyWith(
          transcript: withReply,
          voiceState: VoiceInteractionState.completed,
        );
      case VoiceCommandOutcome.stopAssistance:
        state = state.copyWith(
          transcript: withReply,
          voiceState: VoiceInteractionState.completed,
        );
        await stopAssistance();
      case VoiceCommandOutcome.repeatInstruction:
        state = state.copyWith(
          transcript: withReply,
          voiceState: VoiceInteractionState.completed,
        );
      case VoiceCommandOutcome.notUnderstood:
        state = state.copyWith(
          transcript: withReply,
          voiceState: VoiceInteractionState.notUnderstood,
        );
    }

    await _speakImmediate(result.spokenReply);
    return result.outcome;
  }

  Future<void> _speakImmediate(String text) async {
    state = state.copyWith(lastSpokenText: text, isSpeaking: true);
    try {
      await _voiceService.speakImmediate(text, settings: state.settings);
    } finally {
      state = state.copyWith(isSpeaking: false);
    }
  }

  Future<void> _speakNavigation(String text) async {
    state = state.copyWith(lastSpokenText: text, isSpeaking: true);
    try {
      await _voiceService.speakNavigation(text, settings: state.settings);
    } finally {
      state = state.copyWith(isSpeaking: false);
    }
  }
}

final assistanceCoordinatorProvider =
    NotifierProvider<AssistanceCoordinator, AssistanceState>(
      AssistanceCoordinator.new,
    );
