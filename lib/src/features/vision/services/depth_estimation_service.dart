/// Optional monocular / native depth estimation interface.
///
/// When unavailable, [HazardAnalysisService] communicates approximate visual
/// proximity bands ("very close", "nearby", "ahead") and never invents metres.
abstract class DepthEstimationService {
  bool get isAvailable;
  String get statusLabel;
  Future<double?> estimateCenterDepthMeters();
}

class UnavailableDepthEstimationService implements DepthEstimationService {
  @override
  bool get isAvailable => false;

  @override
  String get statusLabel =>
      'Depth model not active — using visual proximity bands';

  @override
  Future<double?> estimateCenterDepthMeters() async => null;
}
