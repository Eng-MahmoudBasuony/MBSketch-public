import '../../../core/document/domain/video_format.dart';
import '../domain/video_source.dart';

class VideoExportSample {
  const VideoExportSample({
    required this.outputTime,
    required this.clockTime,
    required this.sourceFrame,
  });
  final SourceFrameTime outputTime;
  final Duration clockTime;
  final SourceFrameTime sourceFrame;
}

/// Constant-rate output reads the indexed source image held at each output time;
/// it never reconstructs source PTS from an average frame rate. No legacy scene
/// tail/transition is added. The final sample's duration is explicitly shortened
/// to the authoritative source end by the encoder, rather than extending video.
class VideoExportSchedule {
  const VideoExportSchedule(this.source, this.rate);
  final VideoSource source;
  final VideoRate rate;
  int get frameCount {
    final scaledDuration = source.duration.inMicroseconds * rate.numerator;
    final frameDenominator = Duration.microsecondsPerSecond * rate.denominator;
    return (scaledDuration + frameDenominator - 1) ~/ frameDenominator;
  }

  VideoExportSample sample(int index) {
    if (index < 0 || index >= frameCount) {
      throw RangeError.index(index, this, 'index', null, frameCount);
    }
    final ticks = index * rate.denominator;
    // The microsecond document clock is a rounded representation. Keep the last
    // real sample strictly before the end even when a fractional tick rounds up.
    final rounded = (ticks * Duration.microsecondsPerSecond / rate.numerator)
        .round();
    final clockUs = rounded < source.duration.inMicroseconds
        ? rounded
        : source.duration.inMicroseconds - 1;
    final clock = Duration(microseconds: clockUs);
    final outputTime = SourceFrameTime(ticks, rate.numerator);
    var sourceIndex = source.frameIndexAt(clock);
    // Rounded microseconds may coincide even when the source image is still a
    // fraction of a microsecond in the future. Compare rational media ticks at
    // this boundary; BigInt avoids overflow for long clips/high timescales.
    bool available(int index) {
      final frame = source.frameTicks[index], origin = source.frameTicks.first;
      final frameScale = BigInt.from(frame.timescale);
      final originScale = BigInt.from(origin.timescale);
      final relative =
          BigInt.from(frame.value) * originScale -
          BigInt.from(origin.value) * frameScale;
      return relative * BigInt.from(rate.numerator) <=
          BigInt.from(ticks) * frameScale * originScale;
    }

    while (sourceIndex > 0 && !available(sourceIndex)) {
      sourceIndex--;
    }
    while (sourceIndex + 1 < source.frameTicks.length &&
        available(sourceIndex + 1)) {
      sourceIndex++;
    }
    return VideoExportSample(
      outputTime: outputTime,
      clockTime: clock,
      sourceFrame: source.frameTicks[sourceIndex],
    );
  }
}
