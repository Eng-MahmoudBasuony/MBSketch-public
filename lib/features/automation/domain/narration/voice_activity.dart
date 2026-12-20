import 'dart:math' as math;

import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/voice_clock.dart';
import '../../../../core/rendering/waveform.dart';

/// Find sustained energy inside the audible trim. Bridge short phonetic
/// gaps, but leave room for the pen to rest between phrases.
List<VoiceSpan> voiceActivity(SceneAudioClip placement, Waveform wave) {
  final clip = placement.clip;
  if (clip.volume <= 0 || wave.duration <= 0 || wave.peaks.isEmpty) return [];
  final step = wave.duration / wave.peaks.length;
  final end = math.min(wave.duration, clip.trimStart + placement.duration);
  final first = (clip.trimStart / step).floor();
  final last = (end / step).ceil().clamp(0, wave.peaks.length);
  if (first >= last) return [];
  final levels = wave.peaks.sublist(first, last)..sort();
  final high = levels[(levels.length * .95).floor()];
  final floor = levels[levels.length ~/ 10];
  final threshold = math.max(
    .003,
    math.max(high * .045, math.min(floor * 2.5, high * .35)),
  );
  final result = <VoiceSpan>[];
  double? start;
  var stop = 0.0, hits = 0;
  void finish() {
    if (start != null && hits >= 3) {
      result.add((
        start: placement.start + start!,
        end: placement.start + stop,
      ));
    }
    start = null;
    hits = 0;
  }

  for (var i = first; i < last; i++) {
    if (wave.peaks[i] < threshold) continue;
    final t = math.max(0.0, i * step - clip.trimStart);
    if (start != null && t - stop >= .24) finish();
    start ??= t;
    stop = math.min(end, (i + 1) * step) - clip.trimStart;
    hits++;
  }
  finish();
  return result;
}
