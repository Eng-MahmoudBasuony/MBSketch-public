import 'dart:math' as math;
import 'dart:typed_data';

class Waveform {
  Waveform(Iterable<double> peaks, this.duration)
    : peaks = List<double>.unmodifiable(peaks);
  final List<double> peaks;
  final double duration;
  static Waveform fromPcm(
    Float32List samples,
    int sampleRate, {
    int peaksPerSecond = 50,
  }) {
    if (sampleRate <= 0 || peaksPerSecond <= 0) {
      throw ArgumentError('Invalid sample rate');
    }
    final step = math.max(1, (sampleRate / peaksPerSecond).round());
    return Waveform([
      for (var start = 0; start < samples.length; start += step)
        _peak(samples, start, math.min(start + step, samples.length)),
    ], samples.length / sampleRate);
  }

  static double _peak(Float32List data, int start, int end) {
    var peak = 0.0;
    for (var i = start; i < end; i++) {
      if (data[i].isFinite) peak = math.max(peak, data[i].abs());
    }
    return peak.clamp(0, 1);
  }

  double at(double sourceTime) {
    if (sourceTime < 0 || sourceTime >= duration || peaks.isEmpty) return 0;
    return peaks[(sourceTime / duration * peaks.length).floor().clamp(
      0,
      peaks.length - 1,
    )];
  }
}
