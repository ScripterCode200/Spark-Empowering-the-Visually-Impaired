import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/navigation_models.dart';

/// Interface for device GPS location updates.
abstract class LocationService {
  Future<LocationSnapshot> getCurrentLocation();
  Stream<LocationSnapshot> watchLocation();
}

/// Real device GPS implementation backed by `geolocator`.
class DeviceLocationService implements LocationService {
  Future<String?> _ensureReady() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return 'GPS is turned off on phone';
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return 'Location permission denied';
      }
      if (permission == LocationPermission.deniedForever) {
        return 'Location permanently denied in Settings';
      }
      return null;
    } catch (e) {
      debugPrint('Location check note: $e');
      return 'Location unavailable';
    }
  }

  LocationSnapshot _fromPosition(Position pos) {
    return LocationSnapshot(
      point: LatLngPoint(pos.latitude, pos.longitude),
      accuracyMeters: pos.accuracy,
      speedMps: pos.speed,
      statusLabel: 'Live GPS fix active',
      hasFix: true,
    );
  }

  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    final issue = await _ensureReady();
    if (issue != null) {
      return LocationSnapshot(statusLabel: issue, hasFix: false);
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return _fromPosition(pos);
    } catch (e) {
      debugPrint('GPS fetch note: $e');
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return _fromPosition(last);
      return const LocationSnapshot(
        statusLabel: 'Waiting for GPS signal...',
        hasFix: false,
      );
    }
  }

  @override
  Stream<LocationSnapshot> watchLocation() async* {
    final issue = await _ensureReady();
    if (issue != null) {
      yield LocationSnapshot(statusLabel: issue, hasFix: false);
      return;
    }
    yield* Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 3,
      ),
    ).map(_fromPosition);
  }
}

/// Deterministic location service for automated widget tests.
class SimulatedLocationService implements LocationService {
  @override
  Future<LocationSnapshot> getCurrentLocation() async {
    return const LocationSnapshot(
      point: LatLngPoint(26.9124, 75.7873),
      accuracyMeters: 8,
      statusLabel: 'Test GPS fix',
      hasFix: true,
    );
  }

  @override
  Stream<LocationSnapshot> watchLocation() => const Stream.empty();
}
