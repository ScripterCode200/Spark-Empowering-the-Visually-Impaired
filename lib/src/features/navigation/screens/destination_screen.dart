import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' as osm;

import '../../../core/constants/app_config.dart';
import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../coordinator/assistance_coordinator.dart';
import '../models/navigation_models.dart';

/// Screen C: Destination Input, Voice Input, Walking Route Preview & Start.
class DestinationScreen extends ConsumerStatefulWidget {
  const DestinationScreen({
    super.key,
    required this.onStartNavigation,
    this.initialDestination,
  });

  final VoidCallback onStartNavigation;
  final String? initialDestination;

  @override
  ConsumerState<DestinationScreen> createState() => _DestinationScreenState();
}

class _DestinationScreenState extends ConsumerState<DestinationScreen> {
  late final TextEditingController _destController;

  @override
  void initState() {
    super.initState();
    _destController = TextEditingController(
      text: widget.initialDestination ?? '',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
      coordinator.refreshLocation();
      if (widget.initialDestination != null &&
          widget.initialDestination!.trim().isNotEmpty) {
        coordinator.planWalkingRoute(widget.initialDestination!);
      }
    });
  }

  @override
  void dispose() {
    _destController.dispose();
    super.dispose();
  }

  Future<void> _speakDestination() async {
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
    await coordinator.startLiveMicrophoneListening();
  }

  Future<void> _planRoute() async {
    final query = _destController.text.trim();
    if (query.isEmpty) return;
    await ref
        .read(assistanceCoordinatorProvider.notifier)
        .planWalkingRoute(query);
  }

  @override
  Widget build(BuildContext context) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistanceCoordinatorProvider);
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);

    if (state.isMicListening == false &&
        state.recognizedPreview.isNotEmpty &&
        _destController.text.isEmpty) {
      _destController.text = state.recognizedPreview;
    }

    final route = state.plannedRoute;

    return Scaffold(
      appBar: AppBar(title: const Text('Navigate to Destination')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Current GPS card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusPill(
                        icon: state.locationSnapshot.hasFix
                            ? Icons.gps_fixed_rounded
                            : Icons.gps_not_fixed_rounded,
                        label: state.locationSnapshot.hasFix
                            ? 'Current Location Active'
                            : 'GPS Location',
                        tone: state.locationSnapshot.hasFix
                            ? StatusTone.safe
                            : StatusTone.neutral,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        state.locationSnapshot.formattedCoordinates,
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      SparkActionButton(
                        label: 'Refresh GPS Location',
                        icon: Icons.my_location_rounded,
                        tone: SparkButtonTone.subtle,
                        onPressed: coordinator.refreshLocation,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Destination input + voice button
              TextField(
                controller: _destController,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _planRoute(),
                decoration: InputDecoration(
                  labelText: 'Destination',
                  hintText: 'e.g. Jaipur Railway Station',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: SparkActionButton(
                      label: state.isMicListening
                          ? 'Listening...'
                          : 'Speak Destination',
                      icon: Icons.mic_rounded,
                      tone: SparkButtonTone.secondary,
                      onPressed: state.isMicListening
                          ? coordinator.stopLiveMicrophoneListening
                          : _speakDestination,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SparkActionButton(
                label: state.isCalculatingRoute
                    ? 'Calculating Walking Route...'
                    : 'Calculate Walking Route',
                icon: Icons.directions_walk_rounded,
                onPressed: state.isCalculatingRoute ? null : _planRoute,
              ),

              if (state.routeError != null) ...[
                const SizedBox(height: 14),
                StatusPill(
                  icon: Icons.error_outline_rounded,
                  label: state.routeError!,
                  tone: StatusTone.danger,
                ),
              ],

              // Map + Route preview
              if (route != null) ...[
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusPill(
                          icon: Icons.route_rounded,
                          label:
                              '${route.formattedDistance} • ${route.formattedDuration}',
                          tone: StatusTone.active,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          route.destinationLabel,
                          style: textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Source: ${route.providerName}',
                          style: textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: SizedBox(
                            height: 220,
                            child: _WalkingRouteMap(
                              origin: state.locationSnapshot.point,
                              route: route,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            route.accessibilityNotice,
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SparkActionButton(
                  label: 'Start Navigation & AI Vision',
                  icon: Icons.navigation_rounded,
                  onPressed: () async {
                    await coordinator.startWalkingNavigation(route: route);
                    widget.onStartNavigation();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _WalkingRouteMap extends StatelessWidget {
  const _WalkingRouteMap({
    required this.origin,
    required this.route,
  });

  final LatLngPoint? origin;
  final WalkingRoute route;

  @override
  Widget build(BuildContext context) {
    final center = origin ?? route.destinationPoint;

    if (AppConfig.hasGoogleMapsKey) {
      return gmaps.GoogleMap(
        initialCameraPosition: gmaps.CameraPosition(
          target: gmaps.LatLng(center.latitude, center.longitude),
          zoom: 15.5,
        ),
        myLocationEnabled: true,
        polylines: {
          gmaps.Polyline(
            polylineId: const gmaps.PolylineId('walking_route'),
            color: const Color(0xFF1D4ED8),
            width: 6,
            points: route.polyline
                .map((p) => gmaps.LatLng(p.latitude, p.longitude))
                .toList(growable: false),
          ),
        },
        markers: {
          gmaps.Marker(
            markerId: const gmaps.MarkerId('destination'),
            position: gmaps.LatLng(
              route.destinationPoint.latitude,
              route.destinationPoint.longitude,
            ),
            infoWindow: gmaps.InfoWindow(title: route.destinationLabel),
          ),
        },
      );
    }

    // Keyless OpenStreetMap fallback when GOOGLE_MAPS_API_KEY is unset.
    return FlutterMap(
      options: MapOptions(
        initialCenter: osm.LatLng(center.latitude, center.longitude),
        initialZoom: 15.2,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.spark.assist.spark',
        ),
        PolylineLayer(
          polylines: [
            Polyline(
              points: route.polyline
                  .map((p) => osm.LatLng(p.latitude, p.longitude))
                  .toList(growable: false),
              strokeWidth: 5,
              color: const Color(0xFF1D4ED8),
            ),
          ],
        ),
        MarkerLayer(
          markers: [
            if (origin != null)
              Marker(
                point: osm.LatLng(origin!.latitude, origin!.longitude),
                width: 36,
                height: 36,
                child: const Icon(
                  Icons.my_location_rounded,
                  color: Color(0xFF15803D),
                  size: 32,
                ),
              ),
            Marker(
              point: osm.LatLng(
                route.destinationPoint.latitude,
                route.destinationPoint.longitude,
              ),
              width: 40,
              height: 40,
              child: const Icon(
                Icons.location_on_rounded,
                color: Color(0xFFB91C1C),
                size: 38,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
