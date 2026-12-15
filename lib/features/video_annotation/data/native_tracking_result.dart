import '../domain/contracts/tracking_engine.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_path.dart';

TrackingPath decodeNativeTrackingResult(
  Object? value,
  TrackingRequest request, {
  FrameTransform? anchorTransform,
}) {
  if (value is! Map || value['samples'] is! List) {
    throw const FormatException('Invalid native tracking result.');
  }
  final samples = <TrackingSample>[];
  for (final raw in value['samples'] as List) {
    if (raw is! Map || raw['timeUs'] is! int || raw['status'] is! String) {
      throw const FormatException('Invalid native observation.');
    }
    final time = Duration(microseconds: raw['timeUs'] as int);
    if (time < request.start || time >= request.end) {
      throw const FormatException('Observation outside requested interval.');
    }
    final status = TrackingStatus.values
        .where((s) => s.name == raw['status'])
        .firstOrNull;
    if (status == null) throw const FormatException('Unknown tracking status.');
    FrameTransform? transform;
    final matrix = raw['transform'];
    if (matrix != null) {
      if (matrix is! List ||
          matrix.length != 2 ||
          matrix.any(
            (row) =>
                row is! List || row.length != 3 || row.any((v) => v is! num),
          )) {
        throw const FormatException('Invalid native transform.');
      }
      final numbers = [
        for (final row in matrix)
          for (final v in row as List) (v as num).toDouble(),
      ];
      transform = FrameTransform(
        numbers[0],
        numbers[1],
        numbers[2],
        numbers[3],
        numbers[4],
        numbers[5],
      ).after(anchorTransform ?? FrameTransform.identity);
    }
    samples.add(
      TrackingSample(
        presentationTime: time,
        status: status,
        transform: transform,
      ),
    );
  }
  if (samples.isEmpty ||
      value['frames'] is! int ||
      value['frames'] != samples.length) {
    throw const FormatException('Incomplete native tracking result.');
  }
  return TrackingPath(identity: request.identity, samples: samples);
}
