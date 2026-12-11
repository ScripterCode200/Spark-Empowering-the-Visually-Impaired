import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart' as ph;

/// Android permissions required across Spark's voice, vision, and navigation flows.
enum SparkPermissionType {
  microphone(
    title: 'Microphone Access',
    purpose:
        'Needed when you use voice commands or destination speech input.',
    whenUsed: 'Used during push-to-talk commands and optional "Hey Spark" mode.',
  ),
  camera(
    title: 'Camera Access',
    purpose:
        'Needed to stream rear-camera frames on-device for real-time obstacle detection.',
    whenUsed:
        'Active only while Assistance Mode or Scan Surroundings is running.',
  ),
  location(
    title: 'Location Access',
    purpose:
        'Needed to obtain your GPS position and provide walking turn-by-turn guidance.',
    whenUsed: 'Used during Destination routing and Active Walking Assistance.',
  ),
  notifications(
    title: 'Notification Access',
    purpose:
        'Needed on Android to display active foreground assistance status reliably.',
    whenUsed: 'Shown only while assistance is active.',
  );

  const SparkPermissionType({
    required this.title,
    required this.purpose,
    required this.whenUsed,
  });

  final String title;
  final String purpose;
  final String whenUsed;
}

/// Runtime permission state tracked across onboarding, setup, and settings.
enum SparkPermissionState {
  notAsked('Not configured yet'),
  granted('Allowed'),
  denied('Skipped / Denied');

  const SparkPermissionState(this.label);

  final String label;
}

/// Interface for explained Android runtime permission requests.
abstract class PermissionService {
  Future<SparkPermissionState> requestPermission(SparkPermissionType type);
  Future<SparkPermissionState> checkPermission(SparkPermissionType type);
}

/// Real device runtime permission handler powered by `permission_handler`.
class DevicePermissionService implements PermissionService {
  ph.Permission _mapType(SparkPermissionType type) {
    return switch (type) {
      SparkPermissionType.microphone => ph.Permission.microphone,
      SparkPermissionType.camera => ph.Permission.camera,
      SparkPermissionType.location => ph.Permission.locationWhenInUse,
      SparkPermissionType.notifications => ph.Permission.notification,
    };
  }

  SparkPermissionState _mapStatus(ph.PermissionStatus status) {
    if (status.isGranted || status.isLimited) {
      return SparkPermissionState.granted;
    }
    if (status.isDenied || status.isPermanentlyDenied || status.isRestricted) {
      return SparkPermissionState.denied;
    }
    return SparkPermissionState.notAsked;
  }

  @override
  Future<SparkPermissionState> requestPermission(
    SparkPermissionType type,
  ) async {
    try {
      final status = await _mapType(type).request();
      return _mapStatus(status);
    } catch (e) {
      debugPrint('Permission request note: $e');
      return SparkPermissionState.denied;
    }
  }

  @override
  Future<SparkPermissionState> checkPermission(SparkPermissionType type) async {
    try {
      final status = await _mapType(type).status;
      if (status.isGranted || status.isLimited) {
        return SparkPermissionState.granted;
      }
      return SparkPermissionState.notAsked;
    } catch (_) {
      return SparkPermissionState.notAsked;
    }
  }
}

/// Deterministic permission service for automated tests.
class MockPermissionService implements PermissionService {
  @override
  Future<SparkPermissionState> requestPermission(
    SparkPermissionType type,
  ) async {
    return SparkPermissionState.granted;
  }

  @override
  Future<SparkPermissionState> checkPermission(SparkPermissionType type) async {
    return SparkPermissionState.notAsked;
  }
}
