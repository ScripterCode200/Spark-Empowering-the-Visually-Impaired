import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

import '../../../core/constants/app_config.dart';
import '../models/detected_object.dart';

/// Adapter contract so multiple specialized TFLite models (general YOLO +
/// pothole-specific model) can run through one unified detection pipeline.
abstract class ObjectDetectionAdapter {
  String get adapterId;
  String get displayName;
  bool get isAvailable;
  String get statusMessage;

  Future<void> initialize();
  Future<List<DetectedObject>> detectFromCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required double confidenceThreshold,
  });
  Future<void> dispose();
}

/// Real-time YOLOv8n TFLite object detection running YUV420 preprocessing,
/// LiteRT inference, and NMS completely inside a background [Isolate].
class YoloTfliteAdapter implements ObjectDetectionAdapter {
  YoloTfliteAdapter({
    this.modelAsset = AppConfig.yoloModelAsset,
    this.labelsAsset = AppConfig.cocoLabelsAsset,
    this.adapterId = 'yolov8n_coco',
    this.displayName = 'YOLOv8n Object Detector',
  });

  final String modelAsset;
  final String labelsAsset;

  @override
  final String adapterId;

  @override
  final String displayName;

  Interpreter? _interpreter;
  Isolate? _workerIsolate;
  SendPort? _workerSendPort;
  ReceivePort? _workerReadyPort;
  bool _isAvailable = false;
  String _statusMessage = 'Not initialized yet';
  int _inputSize = 640;
  List<int> _outputShape = const [1, 84, 8400];
  bool _isInferring = false;

  @override
  bool get isAvailable => _isAvailable;

  @override
  String get statusMessage => _statusMessage;

  @override
  Future<void> initialize() async {
    if (_isAvailable && _workerSendPort != null) return;
    try {
      final rawLabels = await rootBundle.loadString(labelsAsset);
      final labels = rawLabels
          .split('\n')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);

      final options = InterpreterOptions()..threads = 4;
      try {
        options.addDelegate(XNNPackDelegate());
      } catch (e) {
        debugPrint('XNNPack delegate fallback to CPU: $e');
      }

      final interpreter = await Interpreter.fromAsset(
        modelAsset,
        options: options,
      );
      _interpreter = interpreter;

      final inputShape = interpreter.getInputTensor(0).shape;
      final outputShape = interpreter.getOutputTensor(0).shape;
      _inputSize = inputShape.length >= 3 ? inputShape[1] : 640;
      _outputShape = outputShape;

      debugPrint(
        'YoloTfliteAdapter loaded $modelAsset: input=$inputShape, output=$outputShape, labels=${labels.length}',
      );

      final readyPort = ReceivePort();
      _workerReadyPort = readyPort;
      _workerIsolate = await Isolate.spawn(
        _yoloWorkerMain,
        _WorkerInitPayload(
          replyTo: readyPort.sendPort,
          interpreterAddress: interpreter.address,
          inputSize: _inputSize,
          outputShape: _outputShape,
          labels: labels,
          adapterId: adapterId,
        ),
        debugName: 'SparkYoloWorker',
      );

      _workerSendPort = await readyPort.first as SendPort;
      _isAvailable = true;
      _statusMessage = 'Active (${_inputSize}x$_inputSize TFLite isolate)';
    } catch (e) {
      debugPrint('YoloTfliteAdapter failed to initialize: $e');
      _isAvailable = false;
      _statusMessage = 'Model load failed: $e';
    }
  }

  @override
  Future<List<DetectedObject>> detectFromCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required double confidenceThreshold,
  }) async {
    final sendPort = _workerSendPort;
    if (!_isAvailable || sendPort == null || _isInferring) {
      return const [];
    }
    if (image.planes.length < 3) {
      return const [];
    }

    _isInferring = true;
    final responsePort = ReceivePort();
    try {
      final yPlane = image.planes[0];
      final uPlane = image.planes[1];
      final vPlane = image.planes[2];

      sendPort.send(
        _WorkerFrameRequest(
          replyTo: responsePort.sendPort,
          width: image.width,
          height: image.height,
          sensorOrientation: sensorOrientation,
          confidenceThreshold: confidenceThreshold,
          yBytes: TransferableTypedData.fromList([yPlane.bytes]),
          uBytes: TransferableTypedData.fromList([uPlane.bytes]),
          vBytes: TransferableTypedData.fromList([vPlane.bytes]),
          yRowStride: yPlane.bytesPerRow,
          uvRowStride: uPlane.bytesPerRow,
          uvPixelStride: uPlane.bytesPerPixel ?? 1,
        ),
      );

      final rawResults = await responsePort.first as List<dynamic>;
      return rawResults
          .cast<Map<String, Object>>()
          .map(
            (m) => DetectedObject(
              className: m['className']! as String,
              confidence: m['confidence']! as double,
              box: NormalizedBox(
                left: m['left']! as double,
                top: m['top']! as double,
                right: m['right']! as double,
                bottom: m['bottom']! as double,
              ),
              region: VisionRegion.values[m['regionIndex']! as int],
              sourceAdapterId: m['adapterId']! as String,
            ),
          )
          .toList(growable: false);
    } catch (e) {
      debugPrint('YoloTfliteAdapter frame error: $e');
      return const [];
    } finally {
      responsePort.close();
      _isInferring = false;
    }
  }

  @override
  Future<void> dispose() async {
    _isAvailable = false;
    _workerSendPort = null;
    _workerReadyPort?.close();
    _workerReadyPort = null;
    _workerIsolate?.kill(priority: Isolate.immediate);
    _workerIsolate = null;
    _interpreter?.close();
    _interpreter = null;
  }
}

/// Adapter slot for a custom pothole-specific TFLite model.
///
/// Honestly reports unavailable when `assets/models/pothole_yolov8n.tflite`
/// is not bundled and never synthesizes fake pothole detections.
class PotholeModelAdapter implements ObjectDetectionAdapter {
  @override
  String get adapterId => 'pothole_tflite';

  @override
  String get displayName => 'Pothole-Specific Detector';

  bool _isAvailable = false;
  String _statusMessage =
      'Not bundled — add ${AppConfig.potholeModelAsset} to enable pothole alerts';
  YoloTfliteAdapter? _delegate;

  @override
  bool get isAvailable => _isAvailable;

  @override
  String get statusMessage => _statusMessage;

  @override
  Future<void> initialize() async {
    try {
      await rootBundle.load(AppConfig.potholeModelAsset);
      final delegate = YoloTfliteAdapter(
        modelAsset: AppConfig.potholeModelAsset,
        labelsAsset: AppConfig.cocoLabelsAsset,
        adapterId: adapterId,
        displayName: displayName,
      );
      await delegate.initialize();
      _delegate = delegate;
      _isAvailable = delegate.isAvailable;
      _statusMessage = delegate.statusMessage;
    } catch (_) {
      _isAvailable = false;
      _statusMessage =
          'Pothole model not bundled (ready for ${AppConfig.potholeModelAsset})';
    }
  }

  @override
  Future<List<DetectedObject>> detectFromCameraImage(
    CameraImage image, {
    required int sensorOrientation,
    required double confidenceThreshold,
  }) async {
    if (!_isAvailable || _delegate == null) return const [];
    return _delegate!.detectFromCameraImage(
      image,
      sensorOrientation: sensorOrientation,
      confidenceThreshold: confidenceThreshold,
    );
  }

  @override
  Future<void> dispose() async {
    await _delegate?.dispose();
  }
}

/// Orchestrates all active [ObjectDetectionAdapter] instances and surfaces
/// honest model readiness statuses.
class ObjectDetectionService {
  ObjectDetectionService({List<ObjectDetectionAdapter>? adapters})
    : _adapters =
          adapters ?? [YoloTfliteAdapter(), PotholeModelAdapter()];

  final List<ObjectDetectionAdapter> _adapters;
  bool _initialized = false;

  bool get isInitialized => _initialized;
  bool get hasAnyModelActive => _adapters.any((a) => a.isAvailable);

  List<VisionAdapterStatus> get adapterStatuses => _adapters
      .map(
        (a) => VisionAdapterStatus(
          adapterId: a.adapterId,
          displayName: a.displayName,
          isAvailable: a.isAvailable,
          statusMessage: a.statusMessage,
        ),
      )
      .toList(growable: false);

  Future<void> initialize() async {
    if (_initialized) return;
    for (final adapter in _adapters) {
      await adapter.initialize();
    }
    _initialized = true;
  }

  Future<List<DetectedObject>> processFrame(
    CameraImage image, {
    required int sensorOrientation,
    required double confidenceThreshold,
  }) async {
    if (!_initialized) return const [];
    final all = <DetectedObject>[];
    for (final adapter in _adapters) {
      if (!adapter.isAvailable) continue;
      final hits = await adapter.detectFromCameraImage(
        image,
        sensorOrientation: sensorOrientation,
        confidenceThreshold: confidenceThreshold,
      );
      all.addAll(hits);
    }
    return all;
  }

  Future<void> dispose() async {
    for (final adapter in _adapters) {
      await adapter.dispose();
    }
    _initialized = false;
  }
}

// --- Background Isolate YUV420 Preprocessing + YOLOv8 Inference + NMS ---

class _WorkerInitPayload {
  const _WorkerInitPayload({
    required this.replyTo,
    required this.interpreterAddress,
    required this.inputSize,
    required this.outputShape,
    required this.labels,
    required this.adapterId,
  });

  final SendPort replyTo;
  final int interpreterAddress;
  final int inputSize;
  final List<int> outputShape;
  final List<String> labels;
  final String adapterId;
}

class _WorkerFrameRequest {
  const _WorkerFrameRequest({
    required this.replyTo,
    required this.width,
    required this.height,
    required this.sensorOrientation,
    required this.confidenceThreshold,
    required this.yBytes,
    required this.uBytes,
    required this.vBytes,
    required this.yRowStride,
    required this.uvRowStride,
    required this.uvPixelStride,
  });

  final SendPort replyTo;
  final int width;
  final int height;
  final int sensorOrientation;
  final double confidenceThreshold;
  final TransferableTypedData yBytes;
  final TransferableTypedData uBytes;
  final TransferableTypedData vBytes;
  final int yRowStride;
  final int uvRowStride;
  final int uvPixelStride;
}

void _yoloWorkerMain(_WorkerInitPayload init) {
  final commandPort = ReceivePort();
  init.replyTo.send(commandPort.sendPort);

  final interpreter = Interpreter.fromAddress(init.interpreterAddress);
  final inputSize = init.inputSize;
  final outShape = init.outputShape;
  final isChannelsFirst =
      outShape.length == 3 && outShape[1] < outShape[2]; // [1, 84, 8400]
  final dim1 = outShape.length >= 2 ? outShape[1] : 84;
  final dim2 = outShape.length >= 3 ? outShape[2] : 8400;

  // Pre-allocate reusable input & output buffers to avoid GC spikes at 5 FPS.
  final inputBuffer = Float32List(1 * inputSize * inputSize * 3);
  final outputFlat = Float32List(1 * dim1 * dim2);

  commandPort.listen((dynamic message) {
    if (message is! _WorkerFrameRequest) return;
    try {
      final y = message.yBytes.materialize().asUint8List();
      final u = message.uBytes.materialize().asUint8List();
      final v = message.vBytes.materialize().asUint8List();

      _fillRotatedResizedRgbFloat32(
        dst: inputBuffer,
        dstSize: inputSize,
        srcWidth: message.width,
        srcHeight: message.height,
        sensorOrientation: message.sensorOrientation,
        yBytes: y,
        uBytes: u,
        vBytes: v,
        yRowStride: message.yRowStride,
        uvRowStride: message.uvRowStride,
        uvPixelStride: message.uvPixelStride,
      );

      interpreter.run(
        inputBuffer.buffer.asUint8List(),
        outputFlat.buffer.asUint8List(),
      );

      final detections = _decodeYoloOutput(
        output: outputFlat,
        isChannelsFirst: isChannelsFirst,
        dim1: dim1,
        dim2: dim2,
        inputSize: inputSize,
        labels: init.labels,
        confidenceThreshold: message.confidenceThreshold,
        adapterId: init.adapterId,
      );
      message.replyTo.send(detections);
    } catch (_) {
      message.replyTo.send(const <Map<String, Object>>[]);
    }
  });
}

void _fillRotatedResizedRgbFloat32({
  required Float32List dst,
  required int dstSize,
  required int srcWidth,
  required int srcHeight,
  required int sensorOrientation,
  required Uint8List yBytes,
  required Uint8List uBytes,
  required Uint8List vBytes,
  required int yRowStride,
  required int uvRowStride,
  required int uvPixelStride,
}) {
  final rot = ((sensorOrientation % 360) + 360) % 360;
  var outIdx = 0;

  for (var dy = 0; dy < dstSize; dy++) {
    final ny = dy / dstSize;
    for (var dx = 0; dx < dstSize; dx++) {
      final nx = dx / dstSize;

      // Map upright portrait normalized (nx, ny) back to sensor coordinates.
      late int sx;
      late int sy;
      switch (rot) {
        case 90:
          sx = (ny * (srcWidth - 1)).round();
          sy = ((1.0 - nx) * (srcHeight - 1)).round();
        case 180:
          sx = ((1.0 - nx) * (srcWidth - 1)).round();
          sy = ((1.0 - ny) * (srcHeight - 1)).round();
        case 270:
          sx = ((1.0 - ny) * (srcWidth - 1)).round();
          sy = (nx * (srcHeight - 1)).round();
        default:
          sx = (nx * (srcWidth - 1)).round();
          sy = (ny * (srcHeight - 1)).round();
      }

      if (sx < 0) sx = 0;
      if (sx >= srcWidth) sx = srcWidth - 1;
      if (sy < 0) sy = 0;
      if (sy >= srcHeight) sy = srcHeight - 1;

      final yIndex = sy * yRowStride + sx;
      final uvIndex = (sy >> 1) * uvRowStride + (sx >> 1) * uvPixelStride;

      final yp = yIndex < yBytes.length ? yBytes[yIndex] : 0;
      final up = uvIndex < uBytes.length ? uBytes[uvIndex] - 128 : 0;
      final vp = uvIndex < vBytes.length ? vBytes[uvIndex] - 128 : 0;

      // Standard BT.601 YUV420 -> RGB normalized to [0.0, 1.0].
      var r = (yp + ((1436 * vp) >> 10));
      var g = (yp - ((352 * up + 731 * vp) >> 10));
      var b = (yp + ((1815 * up) >> 10));

      if (r < 0) {
        r = 0;
      } else if (r > 255) {
        r = 255;
      }
      if (g < 0) {
        g = 0;
      } else if (g > 255) {
        g = 255;
      }
      if (b < 0) {
        b = 0;
      } else if (b > 255) {
        b = 255;
      }

      dst[outIdx++] = r / 255.0;
      dst[outIdx++] = g / 255.0;
      dst[outIdx++] = b / 255.0;
    }
  }
}

List<Map<String, Object>> _decodeYoloOutput({
  required Float32List output,
  required bool isChannelsFirst,
  required int dim1,
  required int dim2,
  required int inputSize,
  required List<String> labels,
  required double confidenceThreshold,
  required String adapterId,
}) {
  final numBoxes = isChannelsFirst ? dim2 : dim1;
  final numChannels = isChannelsFirst ? dim1 : dim2;
  final numClasses = math.min(numChannels - 4, labels.length);
  if (numClasses <= 0) return const [];

  final candidates = <_RawCandidate>[];

  double readAt(int boxIdx, int channelIdx) {
    return isChannelsFirst
        ? output[channelIdx * numBoxes + boxIdx]
        : output[boxIdx * numChannels + channelIdx];
  }

  for (var b = 0; b < numBoxes; b++) {
    var bestClass = -1;
    var bestScore = confidenceThreshold;

    for (var c = 0; c < numClasses; c++) {
      final score = readAt(b, 4 + c);
      if (score > bestScore) {
        bestScore = score;
        bestClass = c;
      }
    }
    if (bestClass < 0) continue;

    var cx = readAt(b, 0);
    var cy = readAt(b, 1);
    var w = readAt(b, 2);
    var h = readAt(b, 3);

    // Handle both normalized [0..1] and pixel-space [0..inputSize] exports.
    if (cx > 2.0 || cy > 2.0 || w > 2.0 || h > 2.0) {
      cx /= inputSize;
      cy /= inputSize;
      w /= inputSize;
      h /= inputSize;
    }

    final left = (cx - w / 2).clamp(0.0, 1.0);
    final top = (cy - h / 2).clamp(0.0, 1.0);
    final right = (cx + w / 2).clamp(0.0, 1.0);
    final bottom = (cy + h / 2).clamp(0.0, 1.0);
    if (right <= left || bottom <= top) continue;

    candidates.add(
      _RawCandidate(
        classIdx: bestClass,
        confidence: bestScore,
        left: left,
        top: top,
        right: right,
        bottom: bottom,
      ),
    );
  }

  candidates.sort((a, b) => b.confidence.compareTo(a.confidence));

  final selected = <_RawCandidate>[];
  const iouThreshold = 0.45;
  const maxDetections = 12;

  for (final cand in candidates) {
    var suppressed = false;
    for (final kept in selected) {
      if (_iou(cand, kept) > iouThreshold) {
        suppressed = true;
        break;
      }
    }
    if (!suppressed) {
      selected.add(cand);
      if (selected.length >= maxDetections) break;
    }
  }

  return selected.map((c) {
    final centerX = (c.left + c.right) / 2;
    final regionIdx = centerX < 0.35 ? 0 : (centerX > 0.65 ? 2 : 1);
    return <String, Object>{
      'className': labels[c.classIdx],
      'confidence': c.confidence,
      'left': c.left,
      'top': c.top,
      'right': c.right,
      'bottom': c.bottom,
      'regionIndex': regionIdx,
      'adapterId': adapterId,
    };
  }).toList(growable: false);
}

double _iou(_RawCandidate a, _RawCandidate b) {
  final interLeft = math.max(a.left, b.left);
  final interTop = math.max(a.top, b.top);
  final interRight = math.min(a.right, b.right);
  final interBottom = math.min(a.bottom, b.bottom);
  final interArea =
      math.max(0.0, interRight - interLeft) *
      math.max(0.0, interBottom - interTop);
  if (interArea <= 0) return 0.0;
  final areaA = (a.right - a.left) * (a.bottom - a.top);
  final areaB = (b.right - b.left) * (b.bottom - b.top);
  final union = areaA + areaB - interArea;
  return union <= 0 ? 0.0 : interArea / union;
}

class _RawCandidate {
  const _RawCandidate({
    required this.classIdx,
    required this.confidence,
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  final int classIdx;
  final double confidence;
  final double left;
  final double top;
  final double right;
  final double bottom;
}
