import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/pen_pacing.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/voice_clock.dart';
import '../drawing_style.dart';

/// Apportion speaking time, not silence. Each layer receives a slice of the
/// same ordered clock, so a pause never consumes an unfinished pen stroke.
final class VoiceSchedule {
  VoiceSchedule(this.fps, {this.strokeTiming});
  final List<List<double>> Function(
    String,
    PenPacing?,
    List<VoiceSpan>,
    double,
  )?
  strokeTiming;
  final double fps;
  final replacements = <String, Graphic>{};
  double cursor = 0;
  double spoken = 0;

  void add(List<GraphicPlan> layers, List<VoiceSpan> windows) {
    // A line with no new artwork is an intentional hold. Otherwise spend
    // its original speech windows exclusively on the visible actions.
    final activeLayers = layers.where((l) => !l.graphic.staticCarry).toList();
    if (activeLayers.isNotEmpty && activeLayers.length != layers.length) {
      for (final layer in layers) {
        final g = layer.graphic;
        if (!g.staticCarry) continue;
        if (g.duration == 0 &&
            g.delay == 0 &&
            !g.sourceJson.containsKey(voiceClockKey)) {
          replacements[g.id] = g;
          continue;
        }
        replacements[g.id] = g.copyWith(
          duration: 0,
          delay: 0,
          sourceJson: {...g.sourceJson}..remove(voiceClockKey),
        );
      }
      layers = activeLayers;
    }
    final active = windows.fold<double>(0, (sum, w) => sum + w.end - w.start);
    final pacing = [
      for (final g in layers) g.pacing ?? PenPacing.build(g.graphic, g.artwork),
    ];
    final weights = [
      for (final (i, g) in layers.indexed)
        pacing[i]?.seconds ?? _weight(g.graphic),
    ];
    final total = weights.reduce((a, b) => a + b);
    final minimum = 2 / fps;
    if (active < minimum * layers.length) {
      throw const EditFailure('NARRATION_TOO_SHORT');
    }
    final available = active - minimum * layers.length;
    var offset = 0.0;
    for (final (i, layer) in layers.indexed) {
      final end = i == layers.length - 1
          ? active
          : offset + minimum + available * weights[i] / total;
      final intervals = _slice(windows, offset, end);
      final start = intervals.first.start;
      final duration = intervals.last.end - start;
      if (intervals.length > 512 || duration > 60) {
        throw const EditFailure('NARRATION_TOO_LONG');
      }
      final g = layer.graphic;
      final spans = [
        for (final w in intervals) [w.start - start, w.end - start],
      ];
      final strokes =
          strokeTiming?.call(g.id, pacing[i], intervals, fps) ??
          const <List<double>>[];
      final metadata = {
        'weight': weights[i],
        'spans': spans,
        if (strokes.isNotEmpty) 'strokes': strokes,
      };
      final delay = math.max(0.0, start - cursor);
      final previous = g.sourceJson[voiceClockKey];
      final pen = pacing[i] != null;
      final same =
          previous is Map &&
          (strokes.isEmpty
              ? previous['strokes'] == null
              : previous['strokes'] is List &&
                    _same(previous['strokes'], strokes)) &&
          previous['weight'] == weights[i] &&
          previous['spans'] is List &&
          _same(previous['spans'], spans) &&
          g.duration == duration &&
          g.delay == delay &&
          (!pen || g.sourceJson[penPacingKey] == true);
      replacements[g.id] = same
          ? g
          : g.copyWith(
              duration: duration,
              delay: delay,
              sourceJson: {
                ...g.sourceJson,
                voiceClockKey: metadata,
                if (pen) penPacingKey: true,
              },
            );
      offset = end;
      cursor = intervals.last.end;
    }
    spoken += active;
  }

  bool _same(List a, List<List<double>> b) =>
      a.length == b.length &&
      b.indexed.every(
        (e) => a[e.$1] is List && listEquals<dynamic>(a[e.$1], e.$2),
      );

  double _weight(Graphic g) {
    final data = g.sourceJson[voiceClockKey];
    final weight = data is Map ? data['weight'] : null;
    return weight is num && weight.isFinite && weight > 0 && weight <= 3600
        ? weight.toDouble()
        : g.duration.clamp(.1, 3600.0);
  }

  List<VoiceSpan> _slice(List<VoiceSpan> windows, double from, double until) {
    var cursor = 0.0;
    final result = <VoiceSpan>[];
    for (final w in windows) {
      final length = w.end - w.start;
      final a = math.max(0.0, from - cursor),
          b = math.min(length, until - cursor);
      if (b - a > 1e-9) result.add((start: w.start + a, end: w.start + b));
      cursor += length;
      if (cursor >= until) break;
    }
    return result;
  }
}
