import 'dart:math' as math;

import '../../../../core/rendering/voice_clock.dart';
import '../../../scene_sync/domain/sync_document.dart';
import 'narration_services.dart';

/// One word may name both an object and its caption. Share only the voiced
/// part of that occurrence. Never move a cue into the following word.
Map<Target, double> visualCueTimes(
  Iterable<String> layers,
  Map<Target, SpeechWord> links,
  List<VoiceSpan> spans,
  double fps,
) {
  final groups = <SpeechWord, List<Target>>{};
  for (final id in layers) {
    final key = (id: id, stroke: 1);
    final word = links[key];
    if (word != null) (groups[word] ??= []).add(key);
  }
  final times = <Target, double>{};
  for (final entry in groups.entries) {
    final word = entry.key;
    final windows = [
      for (final w in spans)
        if (w.start < word.end && w.end > word.start)
          (
            start: math.max(w.start, word.start),
            end: math.min(w.end, word.end),
          ),
    ];
    if (windows.isEmpty) continue;
    final active = windows.fold(0.0, (sum, w) => sum + (w.end - w.start));
    final step = active / entry.value.length;
    for (final (i, target) in entry.value.indexed) {
      if (i > 0 && step < 2 / fps) break;
      var offset = i * step;
      for (final w in windows) {
        if (offset < w.end - w.start) {
          times[target] = w.start + offset;
          break;
        }
        offset -= w.end - w.start;
      }
    }
  }
  return times;
}
