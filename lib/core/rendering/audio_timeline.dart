import 'dart:math' as math;

import '../document/domain/project.dart';
import '../document/domain/scene_audio_rules.dart';
import 'timeline.dart';
import 'export_timeline.dart';

// At the established 48 kHz mix rate this bounds drawing-envelope evaluation
// to 5.33 ms. Decoded WAV packets can span >50 ms and leave sound playing after
// the pen stops. Non-gated audio keeps its original frame layout and filter.
const drawingEnvelopeSamples = 256;
const audioMixSampleRate = 48000;

/// One source interval, shared by preview seeking and export filtering.
class AudioRegion {
  const AudioRegion(
    this.clip, {
    required this.start,
    required this.duration,
    this.loop = false,
    this.drawingWindows,
    this.mixGroup,
    this.sampleAccurateTiming = false,
  });
  final AudioClip clip;
  final double start, duration;
  final bool loop;
  final bool sampleAccurateTiming;
  final String? mixGroup;
  final List<(double, double)>? drawingWindows;
  double gain(double time) {
    if (drawingWindows == null) return 1;
    double gain = 0;
    for (final (start, end) in drawingWindows!) {
      gain = math.max(
        gain,
        math
            .min(1.0, math.min((time - start) / .015, (end - time) / .015))
            .clamp(0.0, 1.0),
      );
    }
    return gain;
  }

  double get trimStart => math.max(0, clip.trimStart);
  double? get trimEnd => clip.trimEnd > trimStart ? clip.trimEnd : null;
  double? sourceTime(double time, {double? naturalDuration}) {
    final elapsed = time - start;
    if (elapsed < 0 || elapsed >= duration) return null;
    final end = trimEnd == null
        ? naturalDuration
        : naturalDuration == null
        ? trimEnd
        : math.min(trimEnd!, naturalDuration);
    final length = end == null ? null : end - trimStart;
    if (length != null && length <= 0) return null;
    if (!loop && length != null && elapsed >= length) return null;
    return trimStart + (loop && length != null ? elapsed % length : elapsed);
  }

  /// Trim before looping: looping the input file reintroduces discarded audio.
  String filter(int input) {
    final trim = sampleAccurateTiming
        ? 'aresample=$audioMixSampleRate,atrim=start_sample=${referenceRound(trimStart * audioMixSampleRate)}'
              '${trimEnd == null ? '' : ':end_sample=${referenceRound(trimEnd! * audioMixSampleRate)}'},asetpts=PTS-STARTPTS'
        : 'atrim=start=$trimStart${trimEnd == null ? '' : ':end=$trimEnd'},asetpts=PTS-STARTPTS,aresample=$audioMixSampleRate';
    // Finite samples cap the loop buffer to at most the required output length.
    final samples =
        (math.min(trimEnd == null ? duration : trimEnd! - trimStart, duration) *
                48000)
            .ceil();
    final envelope = drawingWindows == null
        ? ''
        : ",volume='${drawingWindows!.isEmpty ? '0' : drawingWindows!.map((w) => 'min(1,max(0,min((t-${w.$1})/0.015,(${w.$2}-t)/0.015)))').join('+')}':eval=frame";
    final envelopeFrames = drawingWindows == null
        ? ''
        : 'asetnsamples=n=$drawingEnvelopeSamples:p=0,';
    final durationTrim = sampleAccurateTiming
        ? 'atrim=end_sample=${referenceRound(duration * audioMixSampleRate)}'
        : 'atrim=duration=$duration';
    final delay = sampleAccurateTiming
        ? '${math.max(0, referenceRound(start * audioMixSampleRate))}S'
        : '${math.max(0, referenceRound(start * 1000))}';
    return '[$input:a]$trim,'
        '${loop ? 'aloop=loop=-1:size=${math.max(1, samples)},' : ''}'
        '$durationTrim,${envelopeFrames}volume=${clip.volume.clamp(0, 1)}$envelope,'
        'adelay=$delay:all=1[a$input]';
  }
}

List<AudioRegion> resolveAudioRegions(
  ProjectPlan plan, {
  bool forExport = false,
}) {
  final regions = <AudioRegion>[];
  final duration = forExport
      ? exportFrameCount(plan) / plan.project.settings.videoRate.fps
      : plan.duration;
  if (plan.project.music case final music?) {
    final windows = <(double, double)>[];
    if (music.drawingOnly &&
        plan.project.settings.entrance == Entrance.handDrawn) {
      for (final (index, segment) in plan.segments.indexed) {
        final clock = plan.exportClock.scenes[index];
        final start = forExport
            ? (clock.continuousNarration
                  ? clock.narrationStart
                  : clock.contentStartFrame /
                        plan.project.settings.videoRate.fps)
            : segment.contentStart;
        final length = forExport && !clock.continuousNarration
            ? clock.contentFrames / plan.project.settings.videoRate.fps
            : segment.plan.duration;
        for (final graphic in segment.plan.graphics) {
          final end = math.min(length, graphic.start + graphic.duration);
          if (graphic.artwork.metrics.isNotEmpty && end > graphic.start) {
            windows.add((start + graphic.start, start + end));
          }
        }
      }
    }
    regions.add(
      AudioRegion(
        music,
        start: 0,
        duration: duration,
        loop: true,
        drawingWindows: music.drawingOnly ? windows : null,
      ),
    );
  }
  for (final (index, segment) in plan.segments.indexed) {
    final clock = plan.exportClock.scenes[index];
    final sceneFrames = clock.contentFrames;
    // The source export caps narration at the next scene's content start,
    // including its incoming transition. The last voice may cover the hold.
    // Preview intentionally stops narration during transitions, as WPF does.
    final voiceFrames =
        sceneFrames +
        (index + 1 < plan.segments.length
            ? plan.exportClock.scenes[index + 1].transitionFrames
            : referenceRound(plan.project.settings.videoRate.fps * .5));
    final sceneStart = forExport
        ? (clock.continuousNarration
              ? clock.narrationStart
              : clock.contentStartFrame / plan.project.settings.videoRate.fps)
        : segment.contentStart;
    final available = forExport
        ? voiceFrames / plan.project.settings.videoRate.fps
        : segment.plan.duration;
    for (final placement in segment.plan.scene.audioClips) {
      final remaining = available - placement.start;
      final continuous = forExport && clock.continuousNarration;
      if (remaining <= 0 && !continuous) continue;
      regions.add(
        AudioRegion(
          placement.clip,
          mixGroup:
              sceneNarrationMixGroup(segment.plan.scene) ??
              (segment.plan.scene.audioClips.length > 1
                  ? segment.plan.scene.id
                  : null),
          start: sceneStart + placement.start,
          duration: continuous
              ? placement.duration
              : placement.sourceDuration > 0
              ? math.min(remaining, placement.duration)
              : remaining,
          sampleAccurateTiming: continuous,
        ),
      );
    }
  }
  return List.unmodifiable(regions);
}

String audioMixFilter(List<AudioRegion> regions) {
  final groups = <Object, List<int>>{};
  for (var i = 0; i < regions.length; i++) {
    final key = regions[i].mixGroup == null
        ? (false, i)
        : (true, regions[i].mixGroup);
    groups.putIfAbsent(key, () => []).add(i + 1);
  }
  final filters = [
    for (var i = 0; i < regions.length; i++) regions[i].filter(i + 1),
  ];
  final lanes = <String>[];
  for (final inputs in groups.values) {
    if (inputs.length == 1) {
      lanes.add('[a${inputs.single}]');
      continue;
    }
    final label = 'lane${lanes.length}';
    // Non-overlapping clips are one narration lane. Silent delayed inputs must
    // not attenuate other recordings merely because more clips were imported.
    filters.add(
      '${inputs.map((i) => '[a$i]').join()}'
      'amix=inputs=${inputs.length}:duration=longest:dropout_transition=0:normalize=0[$label]',
    );
    lanes.add('[$label]');
  }
  filters.add(
    lanes.length == 1
        ? '${lanes.single}anull[aout]'
        : '${lanes.join()}'
              'amix=inputs=${lanes.length}:duration=longest:dropout_transition=0:normalize=1[aout]',
  );
  return filters.join(';');
}
