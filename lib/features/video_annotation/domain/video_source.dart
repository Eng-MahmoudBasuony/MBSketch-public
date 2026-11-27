/// Exact media timestamp used for native seek, before rounding for document
/// lookup. Keeping the rational value avoids selecting the preceding frame.
class SourceFrameTime {
  SourceFrameTime(this.value, this.timescale) {
    if (timescale <= 0 || timescale > 0x7fffffff) {
      throw ArgumentError('Invalid media timescale.');
    }
  }
  final int value, timescale;
  int get microseconds =>
      (value / timescale * Duration.microsecondsPerSecond).round();
  @override
  bool operator ==(Object other) =>
      other is SourceFrameTime &&
      value == other.value &&
      timescale == other.timescale;
  @override
  int get hashCode => Object.hash(value, timescale);
}

class VideoSource {
  VideoSource({
    required this.path,
    required this.fingerprint,
    required this.width,
    required this.height,
    required this.duration,
    required Iterable<Duration> frameTimes,
    Iterable<SourceFrameTime>? frameTicks,
    this.firstPresentationTime = Duration.zero,
    this.hasAudio = false,
  }) : frameTimes = List.unmodifiable(frameTimes),
       frameTicks = List.unmodifiable(
         frameTicks ??
             frameTimes.map(
               (time) => SourceFrameTime(
                 time.inMicroseconds + firstPresentationTime.inMicroseconds,
                 Duration.microsecondsPerSecond,
               ),
             ),
       ) {
    if (path.isEmpty ||
        fingerprint.isEmpty ||
        width <= 0 ||
        height <= 0 ||
        duration <= Duration.zero ||
        this.frameTimes.isEmpty) {
      throw ArgumentError('Invalid video source.');
    }
    if (this.frameTicks.length != this.frameTimes.length) {
      throw ArgumentError('Incomplete precise frame index.');
    }
    for (var i = 0; i < this.frameTimes.length; i++) {
      if (this.frameTicks[i].microseconds -
              firstPresentationTime.inMicroseconds !=
          this.frameTimes[i].inMicroseconds) {
        throw ArgumentError('Precise timestamp does not match document frame.');
      }
    }
    Duration? previous;
    for (final time in this.frameTimes) {
      if (time.isNegative ||
          time >= duration ||
          (previous != null && time <= previous)) {
        throw ArgumentError('Invalid video presentation timestamps.');
      }
      previous = time;
    }
    if (this.frameTimes.first != Duration.zero) {
      throw ArgumentError(
        'Document frame times must begin at the source origin.',
      );
    }
  }
  final String path, fingerprint;
  final int width, height;
  final Duration duration, firstPresentationTime;
  final bool hasAudio;
  final List<Duration> frameTimes;
  final List<SourceFrameTime> frameTicks;

  /// The displayed/source frame at a document time. VFR and backward scrubbing
  /// share this lookup; no average-FPS rounding or per-frame preparation.
  int frameIndexAt(Duration time) {
    var low = 0, high = frameTimes.length - 1, result = 0;
    while (low <= high) {
      final middle = (low + high) ~/ 2;
      if (frameTimes[middle] <= time) {
        result = middle;
        low = middle + 1;
      } else {
        high = middle - 1;
      }
    }
    return result;
  }

  Duration frameAt(Duration time) => frameTimes[frameIndexAt(time)];

  /// Frame buttons keep the exact source rational boundary. A timeline seek
  /// inside a held VFR image retains its media clock instead of rewinding to
  /// that image's start. EOF seeks use the final readable image boundary.
  SourceFrameTime seekTimeAt(Duration time) {
    if (time.isNegative || time > duration) {
      throw ArgumentError('Invalid video seek time.');
    }
    final index = frameIndexAt(time);
    if (time == frameTimes[index] || time == duration) {
      return frameTicks[index];
    }
    return SourceFrameTime(
      time.inMicroseconds + firstPresentationTime.inMicroseconds,
      Duration.microsecondsPerSecond,
    );
  }

  bool sameContent(VideoSource other) {
    if (fingerprint != other.fingerprint ||
        width != other.width ||
        height != other.height ||
        duration != other.duration ||
        firstPresentationTime != other.firstPresentationTime ||
        hasAudio != other.hasAudio ||
        frameTimes.length != other.frameTimes.length) {
      return false;
    }
    for (var index = 0; index < frameTimes.length; index++) {
      if (frameTimes[index] != other.frameTimes[index] ||
          frameTicks[index] != other.frameTicks[index]) {
        return false;
      }
    }
    return true;
  }
}
