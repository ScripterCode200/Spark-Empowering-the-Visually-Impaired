import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/theme/spark_theme.dart';
import '../../../shared/widgets/spark_action_button.dart';
import '../../../shared/widgets/status_pill.dart';
import '../../coordinator/assistance_coordinator.dart';
import '../../hazard_detection/models/hazard_alert.dart';
import '../models/detected_object.dart';

/// Screen D: Active Assistance Screen (most important operational screen).
///
/// Combines live rear-camera preview with on-device YOLOv8 bounding-box
/// debugging overlay, prioritized hazard banners, GPS walking step status,
/// and oversized Stop Assistance controls.
class ActiveAssistanceScreen extends ConsumerWidget {
  const ActiveAssistanceScreen({
    super.key,
    required this.onStopAssistance,
  });

  final VoidCallback onStopAssistance;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = SparkPalette.of(context);
    final textTheme = Theme.of(context).textTheme;
    final state = ref.watch(assistanceCoordinatorProvider);
    final coordinator = ref.read(assistanceCoordinatorProvider.notifier);
    final cameraCtrl = coordinator.cameraController;

    final highestHazard =
        state.activeHazards.isNotEmpty
        ? state.activeHazards.first
        : state.lastHazardAlert;

    final hazardTone = switch (highestHazard?.priority) {
      AlertPriority.danger => StatusTone.danger,
      AlertPriority.caution => StatusTone.caution,
      AlertPriority.informational => StatusTone.active,
      null => StatusTone.neutral,
    };

    return Scaffold(
      appBar: AppBar(
        title: Text(
          state.activeRoute?.destinationLabel ??
              (state.mode == AssistanceMode.scanSurroundings
                  ? 'Scan Surroundings'
                  : 'Active Assistance'),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: 'Stop and return home',
          onPressed: () async {
            await coordinator.stopAssistance();
            onStopAssistance();
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Prominent Assistance Active status
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  StatusPill(
                    icon: Icons.shield_rounded,
                    label: 'Assistance Active',
                    tone: StatusTone.safe,
                  ),
                  if (state.inferenceMs > 0)
                    StatusPill(
                      icon: Icons.memory_rounded,
                      label: 'YOLO ${state.inferenceMs} ms',
                      tone: StatusTone.neutral,
                    ),
                ],
              ),
              const SizedBox(height: 14),

              // Live Rear Camera Preview + Real-Time Bounding Box Overlay
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  height: 300,
                  decoration: BoxDecoration(
                    color: palette.surfaceElevated,
                    border: Border.all(
                      color: palette.isHighContrast
                          ? palette.primary
                          : palette.border,
                      width: palette.isHighContrast ? 2.5 : 1.5,
                    ),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child:
                      state.cameraReady &&
                          cameraCtrl != null &&
                          cameraCtrl.value.isInitialized
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            FittedBox(
                              fit: BoxFit.cover,
                              child: SizedBox(
                                width:
                                    cameraCtrl.value.previewSize?.height ?? 480,
                                height:
                                    cameraCtrl.value.previewSize?.width ?? 640,
                                child: CameraPreview(cameraCtrl),
                              ),
                            ),
                            CustomPaint(
                              painter: _DetectionOverlayPainter(
                                detections: state.detections,
                                palette: palette,
                              ),
                            ),
                          ],
                        )
                      : Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.videocam_off_rounded,
                                size: 48,
                                color: palette.textSecondary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                state.cameraError ??
                                    'Starting rear camera and TFLite YOLO...',
                                textAlign: TextAlign.center,
                                style: textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 14),

              // Priority Hazard Alert Card (audio + haptic backed)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusPill(
                        icon: _priorityIcon(highestHazard?.priority),
                        label: highestHazard != null
                            ? '${highestHazard.priority.label}: ${highestHazard.displayTitle}'
                            : 'Scanning forward view',
                        tone: hazardTone,
                      ),
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          highestHazard?.spokenMessage ??
                              'No object hazard triggered. Proceed carefully with your cane or guide aid.',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      if (state.detections.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Detections: ${state.detections.take(4).map((d) => "${d.className} ${(d.confidence * 100).round()}% (${d.region.name})").join(" • ")}',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Walking Navigation Status Card (when active route exists)
              if (state.activeRoute != null) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        StatusPill(
                          icon: state.hasArrived
                              ? Icons.flag_rounded
                              : Icons.directions_walk_rounded,
                          label: state.hasArrived
                              ? 'Arrived at destination'
                              : 'Step ${state.currentStepIndex + 1} of ${state.activeRoute!.steps.length}',
                          tone: state.hasArrived
                              ? StatusTone.safe
                              : StatusTone.active,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          state.currentStep?.spokenSummary ??
                              state.activeRoute!.destinationLabel,
                          style: textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'GPS: ${state.locationSnapshot.formattedCoordinates}',
                          style: textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Honest Model & Depth Adapter Statuses
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('On-Device AI Status', style: textTheme.titleMedium),
                      const SizedBox(height: 8),
                      for (final adapter in state.adapterStatuses) ...[
                        Row(
                          children: [
                            Icon(
                              adapter.isAvailable
                                  ? Icons.check_circle_rounded
                                  : Icons.info_outline_rounded,
                              size: 18,
                              color: adapter.isAvailable
                                  ? palette.safe
                                  : palette.caution,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${adapter.displayName}: ${adapter.statusMessage}',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Text(
                        state.depthStatusLabel,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppConfig.accessibilityDisclaimer,
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              SparkActionButton(
                label: 'Repeat Last Instruction',
                icon: Icons.replay_rounded,
                tone: SparkButtonTone.secondary,
                onPressed: coordinator.repeatLastInstruction,
              ),
              const SizedBox(height: 12),
              SparkActionButton(
                label: 'Stop Assistance',
                icon: Icons.stop_circle_rounded,
                tone: SparkButtonTone.danger,
                onPressed: () async {
                  await coordinator.stopAssistance();
                  onStopAssistance();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _priorityIcon(AlertPriority? priority) {
    return switch (priority) {
      AlertPriority.danger => Icons.report_rounded,
      AlertPriority.caution => Icons.warning_amber_rounded,
      AlertPriority.informational => Icons.info_outline_rounded,
      null => Icons.radar_rounded,
    };
  }
}

class _DetectionOverlayPainter extends CustomPainter {
  _DetectionOverlayPainter({
    required this.detections,
    required this.palette,
  });

  final List<DetectedObject> detections;
  final SparkPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw subtle Left / Centre / Right walking corridor dividers.
    final guidePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.25)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(size.width * 0.35, 0),
      Offset(size.width * 0.35, size.height),
      guidePaint,
    );
    canvas.drawLine(
      Offset(size.width * 0.65, 0),
      Offset(size.width * 0.65, size.height),
      guidePaint,
    );

    for (final det in detections) {
      final rect = det.box.toRect(size);
      final color = det.region == VisionRegion.centre
          ? palette.danger
          : palette.accent;
      final boxPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(8)),
        boxPaint,
      );

      final textPainter = TextPainter(
        text: TextSpan(
          text:
              '${det.className} ${(det.confidence * 100).round()}% (${det.region.name})',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w700,
            backgroundColor: Color(0xCC0B1324),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: size.width - rect.left.clamp(0.0, size.width - 40));

      final dy = (rect.top - 20).clamp(4.0, size.height - 20);
      final dx = rect.left.clamp(4.0, size.width - textPainter.width - 4);
      textPainter.paint(canvas, Offset(dx, dy));
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionOverlayPainter oldDelegate) {
    return oldDelegate.detections != detections;
  }
}
