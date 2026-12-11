import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../core/constants/app_config.dart';
import '../models/navigation_models.dart';

/// Resolves destinations and calculates pedestrian walking routes via:
/// 1. Google Maps Platform Routes API v2 (when `GOOGLE_MAPS_API_KEY` is provided)
/// 2. Keyless OpenStreetMap Nominatim + OSRM Foot Routing fallback.
abstract class RouteService {
  Future<WalkingRoute> calculateWalkingRoute({
    required LatLngPoint origin,
    required String destinationQuery,
    LatLngPoint? knownDestination,
  });

  double minDistanceToRouteMeters(
    LatLngPoint position,
    List<LatLngPoint> polyline,
  );
}

class HybridWalkingRouteService implements RouteService {
  HybridWalkingRouteService({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<WalkingRoute> calculateWalkingRoute({
    required LatLngPoint origin,
    required String destinationQuery,
    LatLngPoint? knownDestination,
  }) async {
    final trimmed = destinationQuery.trim();
    if (trimmed.isEmpty && knownDestination == null) {
      throw RouteLookupException('Please enter or speak a destination.');
    }

    if (AppConfig.hasGoogleMapsKey) {
      try {
        return await _calculateViaGoogleRoutes(
          origin: origin,
          destinationQuery: trimmed,
          knownDestination: knownDestination,
        );
      } catch (e) {
        debugPrint('Google Routes fallback to OSRM: $e');
      }
    }

    return _calculateViaOsmAndOsrm(
      origin: origin,
      destinationQuery: trimmed,
      knownDestination: knownDestination,
    );
  }

  Future<WalkingRoute> _calculateViaGoogleRoutes({
    required LatLngPoint origin,
    required String destinationQuery,
    LatLngPoint? knownDestination,
  }) async {
    final apiKey = AppConfig.googleMapsApiKey;
    final resolved =
        knownDestination != null
        ? _GeocodedPlace(destinationQuery, knownDestination)
        : await _geocodeGoogle(destinationQuery, origin, apiKey);

    final uri = Uri.parse(
      'https://routes.googleapis.com/directions/v2:computeRoutes',
    );
    final body = jsonEncode({
      'origin': {
        'location': {
          'latLng': {
            'latitude': origin.latitude,
            'longitude': origin.longitude,
          },
        },
      },
      'destination': {
        'location': {
          'latLng': {
            'latitude': resolved.point.latitude,
            'longitude': resolved.point.longitude,
          },
        },
      },
      'travelMode': 'WALK',
      'computeAlternativeRoutes': false,
      'languageCode': 'en-US',
      'units': 'METRIC',
    });

    final response = await _client
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'X-Goog-Api-Key': apiKey,
            'X-Goog-FieldMask':
                'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline,routes.legs.steps',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 12));

    if (response.statusCode != 200) {
      throw RouteLookupException(
        'Google Routes API returned HTTP ${response.statusCode}.',
      );
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    final routes = decoded['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) {
      throw RouteLookupException(
        'No walking route found to "${resolved.label}".',
      );
    }

    final route = routes.first as Map<String, dynamic>;
    final totalDist = (route['distanceMeters'] as num?)?.toDouble() ?? 0.0;
    final durationRaw = (route['duration'] as String?) ?? '0s';
    final totalDuration =
        int.tryParse(durationRaw.replaceAll('s', '')) ?? 0;

    final encodedPoly =
        ((route['polyline'] as Map<String, dynamic>?)?['encodedPolyline']
            as String?) ??
        '';
    final polyline = encodedPoly.isNotEmpty
        ? _decodeEncodedPolyline(encodedPoly)
        : <LatLngPoint>[origin, resolved.point];

    final legs = (route['legs'] as List<dynamic>?) ?? const [];
    final rawSteps = legs.isNotEmpty
        ? ((legs.first as Map<String, dynamic>)['steps'] as List<dynamic>?) ??
              const []
        : const [];

    final steps = rawSteps.map((raw) {
      final stepMap = raw as Map<String, dynamic>;
      final nav =
          (stepMap['navigationInstruction'] as Map<String, dynamic>?) ??
          const {};
      final endLatLng =
          ((stepMap['endLocation'] as Map<String, dynamic>?)?['latLng']
              as Map<String, dynamic>?) ??
          const {};
      return WalkingStep(
        instruction:
            (nav['instructions'] as String?) ?? 'Continue walking ahead',
        distanceMeters: (stepMap['distanceMeters'] as num?)?.toDouble() ?? 0.0,
        maneuverType: (nav['maneuver'] as String?) ?? 'STRAIGHT',
        endPoint: LatLngPoint(
          (endLatLng['latitude'] as num?)?.toDouble() ??
              resolved.point.latitude,
          (endLatLng['longitude'] as num?)?.toDouble() ??
              resolved.point.longitude,
        ),
      );
    }).toList(growable: false);

    return WalkingRoute(
      destinationLabel: resolved.label,
      destinationPoint: resolved.point,
      totalDistanceMeters: totalDist,
      totalDurationSeconds: totalDuration,
      steps: steps.isNotEmpty
          ? steps
          : [
              WalkingStep(
                instruction: 'Walk toward ${resolved.label}',
                distanceMeters: totalDist,
                endPoint: resolved.point,
              ),
            ],
      polyline: polyline,
      providerName: 'Google Routes API (Walking)',
      accessibilityNotice:
          'Google walking route loaded. Sidewalk and accessibility details may be incomplete.',
    );
  }

  Future<_GeocodedPlace> _geocodeGoogle(
    String query,
    LatLngPoint bias,
    String apiKey,
  ) async {
    final uri = Uri.https('maps.googleapis.com', '/maps/api/geocode/json', {
      'address': query,
      'bounds':
          '${bias.latitude - 0.25},${bias.longitude - 0.25}|${bias.latitude + 0.25},${bias.longitude + 0.25}',
      'key': apiKey,
    });
    final res = await _client.get(uri).timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw RouteLookupException('Geocoding failed (${res.statusCode}).');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final results = data['results'] as List<dynamic>?;
    if (results == null || results.isEmpty) {
      throw RouteLookupException('Could not find "$query".');
    }
    final first = results.first as Map<String, dynamic>;
    final loc =
        ((first['geometry'] as Map<String, dynamic>)['location']
            as Map<String, dynamic>);
    return _GeocodedPlace(
      (first['formatted_address'] as String?) ?? query,
      LatLngPoint(
        (loc['lat'] as num).toDouble(),
        (loc['lng'] as num).toDouble(),
      ),
    );
  }

  Future<WalkingRoute> _calculateViaOsmAndOsrm({
    required LatLngPoint origin,
    required String destinationQuery,
    LatLngPoint? knownDestination,
  }) async {
    final resolved = knownDestination != null
        ? _GeocodedPlace(destinationQuery, knownDestination)
        : await _geocodeNominatim(destinationQuery, origin);

    final coords =
        '${origin.longitude},${origin.latitude};${resolved.point.longitude},${resolved.point.latitude}';
    final osrmUri = Uri.parse(
      'https://router.project-osrm.org/route/v1/foot/$coords?overview=full&geometries=geojson&steps=true',
    );

    final res = await _client
        .get(osrmUri, headers: {'User-Agent': 'SparkAssistiveNav/1.0'})
        .timeout(const Duration(seconds: 12));

    if (res.statusCode != 200) {
      throw RouteLookupException(
        'Walking routing service returned HTTP ${res.statusCode}.',
      );
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final routes = decoded['routes'] as List<dynamic>?;
    if (routes == null || routes.isEmpty) {
      throw RouteLookupException(
        'No walking path found to "${resolved.label}".',
      );
    }

    final route = routes.first as Map<String, dynamic>;
    final totalDist = (route['distance'] as num?)?.toDouble() ?? 0.0;
    final totalDuration = ((route['duration'] as num?) ?? 0).round();

    final geometry =
        (route['geometry'] as Map<String, dynamic>?)?['coordinates']
            as List<dynamic>? ??
        const [];
    final polyline = geometry
        .map((c) {
          final pair = c as List<dynamic>;
          return LatLngPoint(
            (pair[1] as num).toDouble(),
            (pair[0] as num).toDouble(),
          );
        })
        .toList(growable: false);

    final legs = (route['legs'] as List<dynamic>?) ?? const [];
    final rawSteps = legs.isNotEmpty
        ? ((legs.first as Map<String, dynamic>)['steps'] as List<dynamic>?) ??
              const []
        : const [];

    final steps = rawSteps.map((raw) {
      final stepMap = raw as Map<String, dynamic>;
      final maneuver =
          (stepMap['maneuver'] as Map<String, dynamic>?) ?? const {};
      final loc = (maneuver['location'] as List<dynamic>?) ?? const [];
      final type = (maneuver['type'] as String?) ?? 'continue';
      final modifier = (maneuver['modifier'] as String?) ?? '';
      final street = (stepMap['name'] as String?) ?? '';

      return WalkingStep(
        instruction: _formatOsrmInstruction(
          type: type,
          modifier: modifier,
          streetName: street,
        ),
        distanceMeters: (stepMap['distance'] as num?)?.toDouble() ?? 0.0,
        maneuverType: modifier.isNotEmpty ? modifier : type,
        endPoint: loc.length >= 2
            ? LatLngPoint(
                (loc[1] as num).toDouble(),
                (loc[0] as num).toDouble(),
              )
            : resolved.point,
      );
    }).toList(growable: false);

    return WalkingRoute(
      destinationLabel: resolved.label,
      destinationPoint: resolved.point,
      totalDistanceMeters: totalDist,
      totalDurationSeconds: totalDuration,
      steps: steps.isNotEmpty
          ? steps
          : [
              WalkingStep(
                instruction: 'Walk toward ${resolved.label}',
                distanceMeters: totalDist,
                endPoint: resolved.point,
              ),
            ],
      polyline: polyline.isNotEmpty ? polyline : [origin, resolved.point],
      providerName: 'OpenStreetMap / OSRM Foot Routing (Keyless)',
      accessibilityNotice:
          'OpenStreetMap walking route loaded. Sidewalk and crossing accessibility data may be incomplete.',
    );
  }

  Future<_GeocodedPlace> _geocodeNominatim(
    String query,
    LatLngPoint bias,
  ) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
      'q': query,
      'format': 'jsonv2',
      'limit': '1',
      'viewbox':
          '${bias.longitude - 0.35},${bias.latitude + 0.35},${bias.longitude + 0.35},${bias.latitude - 0.35}',
    });

    final res = await _client
        .get(uri, headers: {'User-Agent': 'SparkAssistiveNav/1.0'})
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      throw RouteLookupException('Destination search failed (${res.statusCode}).');
    }

    final list = jsonDecode(res.body) as List<dynamic>;
    if (list.isEmpty) {
      throw RouteLookupException(
        'Could not find "$query". Try adding a city or landmark name.',
      );
    }

    final first = list.first as Map<String, dynamic>;
    final displayName = (first['display_name'] as String?) ?? query;
    final shortLabel = displayName.split(',').take(2).join(', ').trim();

    return _GeocodedPlace(
      shortLabel.isNotEmpty ? shortLabel : query,
      LatLngPoint(
        double.parse(first['lat'] as String),
        double.parse(first['lon'] as String),
      ),
    );
  }

  String _formatOsrmInstruction({
    required String type,
    required String modifier,
    required String streetName,
  }) {
    final road = streetName.trim().isNotEmpty ? ' onto $streetName' : '';
    if (type == 'arrive') return 'You have reached your destination';
    if (type == 'depart') {
      return 'Start walking${modifier.isNotEmpty ? " $modifier" : ""}$road';
    }
    if (type == 'turn' || type == 'end of road' || type == 'fork') {
      final dir = modifier.isNotEmpty ? modifier : 'ahead';
      return 'Turn $dir$road';
    }
    return 'Continue${modifier.isNotEmpty ? " $modifier" : " straight"}$road';
  }

  List<LatLngPoint> _decodeEncodedPolyline(String encoded) {
    final points = <LatLngPoint>[];
    var index = 0;
    var lat = 0;
    var lng = 0;

    while (index < encoded.length) {
      var shift = 0;
      var result = 0;
      int b;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < encoded.length);
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      points.add(LatLngPoint(lat / 1e5, lng / 1e5));
    }
    return points;
  }

  @override
  double minDistanceToRouteMeters(
    LatLngPoint position,
    List<LatLngPoint> polyline,
  ) {
    if (polyline.isEmpty) return 0.0;
    var best = double.infinity;
    for (final pt in polyline) {
      final d = position.distanceMetersTo(pt);
      best = math.min(best, d);
    }
    return best;
  }
}

/// Deterministic offline route service for widget tests.
class MockWalkingRouteService implements RouteService {
  @override
  Future<WalkingRoute> calculateWalkingRoute({
    required LatLngPoint origin,
    required String destinationQuery,
    LatLngPoint? knownDestination,
  }) async {
    final dest =
        knownDestination ??
        LatLngPoint(origin.latitude + 0.004, origin.longitude + 0.003);
    return WalkingRoute(
      destinationLabel: destinationQuery,
      destinationPoint: dest,
      totalDistanceMeters: 520,
      totalDurationSeconds: 390,
      steps: [
        WalkingStep(
          instruction: 'Walk straight along Station Road',
          distanceMeters: 240,
          endPoint: LatLngPoint(origin.latitude + 0.002, origin.longitude),
        ),
        WalkingStep(
          instruction: 'Turn left toward $destinationQuery',
          distanceMeters: 280,
          maneuverType: 'left',
          endPoint: dest,
        ),
      ],
      polyline: [origin, dest],
      providerName: 'Test Walking Route',
      accessibilityNotice:
          'Walking route sidewalk and accessibility information may be incomplete.',
    );
  }

  @override
  double minDistanceToRouteMeters(
    LatLngPoint position,
    List<LatLngPoint> polyline,
  ) => 0.0;
}

class RouteLookupException implements Exception {
  RouteLookupException(this.message);
  final String message;

  @override
  String toString() => message;
}

class _GeocodedPlace {
  const _GeocodedPlace(this.label, this.point);
  final String label;
  final LatLngPoint point;
}
