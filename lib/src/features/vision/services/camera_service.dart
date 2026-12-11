import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';

/// Manages the rear smartphone camera preview and throttled frame stream.
class CameraService {
  CameraController? _controller;
  bool _isStreaming = false;
  bool _isProcessingFrame = false;
  DateTime _lastDispatchedAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _sensorOrientation = 90;

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;
  bool get isStreaming => _isStreaming;
  int get sensorOrientation => _sensorOrientation;

  Future<bool> initializeRearCamera() async {
    try {
      if (_controller != null && _controller!.value.isInitialized) {
        return true;
      }
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        debugPrint('CameraService: no cameras found on device.');
        return false;
      }
      final rear = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      _sensorOrientation = rear.sensorOrientation;

      final ctrl = CameraController(
        rear,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await ctrl.initialize();
      _controller = ctrl;
      return true;
    } catch (e) {
      debugPrint('CameraService init error: $e');
      return false;
    }
  }

  /// Starts streaming camera frames at [targetFps], dropping any frames that
  /// arrive while an inference pass is already executing.
  Future<bool> startFrameStream({
    required double targetFps,
    required Future<void> Function(CameraImage image, int sensorOrientation)
    onFrame,
  }) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return false;
    if (_isStreaming) return true;

    final minIntervalMs = (1000 / targetFps.clamp(1.0, 10.0)).round();
    _isStreaming = true;

    try {
      await ctrl.startImageStream((CameraImage image) {
        if (!_isStreaming || _isProcessingFrame) return;
        final now = DateTime.now();
        if (now.difference(_lastDispatchedAt).inMilliseconds < minIntervalMs) {
          return;
        }
        _lastDispatchedAt = now;
        _isProcessingFrame = true;

        onFrame(image, _sensorOrientation).whenComplete(() {
          _isProcessingFrame = false;
        });
      });
      return true;
    } catch (e) {
      debugPrint('CameraService stream start error: $e');
      _isStreaming = false;
      return false;
    }
  }

  Future<void> stopFrameStream() async {
    _isStreaming = false;
    _isProcessingFrame = false;
    final ctrl = _controller;
    if (ctrl != null && ctrl.value.isStreamingImages) {
      try {
        await ctrl.stopImageStream();
      } catch (e) {
        debugPrint('CameraService stop stream note: $e');
      }
    }
  }

  Future<void> dispose() async {
    await stopFrameStream();
    final ctrl = _controller;
    _controller = null;
    if (ctrl != null) {
      try {
        await ctrl.dispose();
      } catch (_) {}
    }
  }
}
