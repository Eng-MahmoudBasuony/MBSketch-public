import 'dart:math' as math;

import '../../../../core/rendering/voice_clock.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/pen_pacing.dart';
import 'word_targets.dart';
import 'narration_services.dart';
import 'voice_schedule.dart';
import 'visual_sequence.dart';
import 'visual_cue_times.dart';

/// Split only where both sides have enough speaking time for the pen.
final class WordAlignment {
  WordAlignment(this.targets);
  final WordTargets targets;
  Map<Target, double> _cueTimes = const {};
  final matches = <Map<String, Object>>[];

  Iterable<double> _starts(Target target, List<VoiceSpan> windows) sync* {
    if (_cueTimes[target] case final double time) {
      if (time >= windows.first.start && time < windows.last.end) yield time;
      return;
    }
    final terms = targets.terms[target];
    if (terms == null) return;
    final exact = targets.visual[target];
    for (final word
        in exact == null ? targets.words.occurrences(terms) : [exact]) {
      if (word.start >= windows.last.end) break;
      if (word.end <= windows.first.start) continue;
      for (final w in windows) {
        if (word.start < w.end &&
            word.end > w.start &&
            word.start >= w.start - .08) {
          yield math.max(w.start, word.start);
          break;
        }
      }
    }
  }

  List<VoiceSpan> _slice(List<VoiceSpan> windows, double start, double end) => [
    for (final w in windows)
      if (w.end > start && w.start < end)
        (start: math.max(start, w.start), end: math.min(end, w.end)),
  ];
  double _length(List<VoiceSpan> spans) =>
      spans.fold(0.0, (s, w) => s + w.end - w.start);
  void _record(Target key, double time) {
    matches.add({
      'graphicId': key.id,
      'stroke': key.stroke,
      'sceneSeconds': time,
      if (targets.visual[key] case final word?) 'wordStartSeconds': word.start,
    });
  }

  double? _offset(Target key, List<VoiceSpan> windows) {
    final start = _starts(key, windows).firstOrNull;
    return start == null
        ? null
        : _length(_slice(windows, windows.first.start, start));
  }

  void schedule(
    VoiceSchedule voice,
    List<GraphicPlan> layers,
    List<VoiceSpan> windows,
  ) {
    if (targets.visual.isNotEmpty) {
      _cueTimes = visualCueTimes(
        layers.map((l) => l.graphic.id),
        targets.visual,
        windows,
        voice.fps,
      );
    }
    final allowed = targets.visual.isEmpty
        ? null
        : visualSequence(
            [
              for (final layer in layers)
                _offset((id: layer.graphic.id, stroke: 1), windows),
            ],
            _length(windows),
            2 / voice.fps,
          );
    var from = 0;
    final end = windows.last.end;
    for (final (i, layer) in layers.indexed) {
      if (allowed != null && !allowed.contains(i)) continue;
      final key = (id: layer.graphic.id, stroke: 1);
      for (final time in _starts(key, windows)) {
        final before = _slice(windows, windows.first.start, time);
        final after = _slice(windows, time, end);
        if (_length(before) < (i - from) * 2 / voice.fps ||
            _length(after) < (layers.length - i) * 2 / voice.fps) {
          continue;
        }
        if (i > from) voice.add(layers.sublist(from, i), before);
        from = i;
        windows = after;
        _record(key, time);
        break;
      }
    }
    voice.add(layers.sublist(from), windows);
  }

  List<List<double>> strokes(
    String id,
    PenPacing? pacing,
    List<VoiceSpan> windows,
    double fps,
  ) {
    final keys =
        targets.terms.keys.where((k) => k.id == id && k.stroke > 1).toList()
          ..sort((a, b) => a.stroke.compareTo(b.stroke));
    final points = <List<double>>[];
    final duration = _length(windows);
    final allowed = targets.visual.isEmpty
        ? null
        : visualSequence(
            [for (final key in keys) _offset(key, windows)],
            duration,
            2 / fps,
            strokes: true,
          );
    for (final (i, key) in keys.indexed) {
      if (allowed != null && !allowed.contains(i)) continue;
      final progress = pacing?.motion.strokeStart(key.stroke);
      if (progress == null) throw WordTargets.invalid;
      for (final time in _starts(key, windows)) {
        final elapsed = _length(_slice(windows, windows.first.start, time));
        final previous = points.isEmpty ? 0.0 : points.last.first;
        if (elapsed - previous * duration < 2 / fps ||
            duration - elapsed < 2 / fps) {
          continue;
        }
        points.add([elapsed / duration, progress]);
        _record(key, time);
        break;
      }
    }
    return points;
  }
}
