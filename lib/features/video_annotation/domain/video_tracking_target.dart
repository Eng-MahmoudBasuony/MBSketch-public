import 'tracking_path.dart';
import 'tracking_region.dart';

class VideoTrackingTarget {
  VideoTrackingTarget({
    required this.identity,
    required this.anchorTime,
    required this.region,
    required this.viewport,
    this.path,
  }) {
    if (anchorTime.isNegative || (path != null && path!.identity != identity)) {
      throw ArgumentError('Invalid tracking target.');
    }
  }
  final TrackingIdentity identity;
  final Duration anchorTime;
  final TrackingRegion region, viewport;
  final TrackingPath? path;
  String get id => identity.targetId;

  VideoTrackingTarget withPath(TrackingPath value) {
    if (value.identity != identity) throw StateError('Stale tracking result.');
    if (identical(path, value)) return this;
    return VideoTrackingTarget(
      identity: identity,
      anchorTime: anchorTime,
      region: region,
      viewport: viewport,
      path: value,
    );
  }
}
