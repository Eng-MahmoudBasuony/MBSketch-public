/// A scene owns a contiguous range of source words. The model selects ranges,
/// never replacement narration; this keeps recording timing authoritative.
List<String> referenceNarrationSegments(
  List<dynamic> scenes,
  List<String> words,
) {
  var cursor = 0;
  final narration = <String>[];
  for (final raw in scenes) {
    if (raw is! Map ||
        raw['firstWord'] is! int ||
        raw['lastWord'] is! int ||
        raw['firstWord'] != cursor ||
        raw['lastWord'] < cursor ||
        raw['lastWord'] >= words.length) {
      throw const FormatException('Narration does not match the recording');
    }
    final end = (raw['lastWord'] as int) + 1;
    narration.add(words.sublist(cursor, end).join(' '));
    cursor = end;
  }
  if (words.isEmpty || cursor != words.length) {
    throw const FormatException('Narration does not match the recording');
  }
  return List.unmodifiable(narration);
}

class ReferenceWordTiming {
  const ReferenceWordTiming(this.start, this.end);
  final double start, end;
}

void validateReferenceWordTimings(
  List<String>? words,
  List<ReferenceWordTiming>? timings,
) {
  if (words != null &&
      (words.isEmpty || words.any((word) => word.trim().isEmpty))) {
    throw const FormatException('Invalid narration timing');
  }
  if (timings == null) return;
  if (words == null || words.isEmpty || words.length != timings.length) {
    throw const FormatException('Invalid narration timing');
  }
  var previous = 0.0;
  for (final timing in timings) {
    if (!timing.start.isFinite ||
        !timing.end.isFinite ||
        timing.start < previous ||
        timing.end <= timing.start) {
      throw const FormatException('Invalid narration timing');
    }
    previous = timing.start;
  }
}
