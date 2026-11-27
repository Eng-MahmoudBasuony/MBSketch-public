import 'frame_transform.dart';
import 'tracking_path.dart';
import 'tracking_region.dart';

/// An explicit box correction maps the original target to its observed bounds.
/// It never extrapolates across a lost frame or changes the content viewport.
class TrackingCorrection {
  static TrackingSample fromRegions({
    required Duration frame,
    required TrackingRegion original,
    required TrackingRegion observed,
    required TrackingRegion viewport,
  }) {
    if (frame.isNegative ||
        observed.x < viewport.x ||
        observed.y < viewport.y ||
        observed.x + observed.width > viewport.x + viewport.width ||
        observed.y + observed.height > viewport.y + viewport.height) {
      throw ArgumentError('Correction must remain inside the content area.');
    }
    // Box gestures are imprecise. The qualified drawing/tracking pipeline uses
    // uniform zoom, so keep proportions and align the observed centre instead
    // of introducing unsupported skew from a few pixels of selection error.
    final scale = observed.width / original.width;
    final top = observed.y + (observed.height - original.height * scale) / 2;
    if (top < viewport.y ||
        top + original.height * scale > viewport.y + viewport.height) {
      throw ArgumentError('Corrected target must fit inside the content area.');
    }
    return TrackingSample(
      presentationTime: frame,
      status: TrackingStatus.valid,
      origin: TrackingSampleOrigin.manual,
      transform: FrameTransform(
        scale,
        0,
        observed.x - scale * original.x,
        0,
        scale,
        top - scale * original.y,
      ),
    );
  }
}
