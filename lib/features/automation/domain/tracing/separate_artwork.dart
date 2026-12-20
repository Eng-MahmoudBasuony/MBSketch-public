import 'dart:math' as math;

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/raster_artwork.dart';
import '../../../../core/rendering/artwork.dart';
import '../../../../core/rendering/timeline.dart';
import '../../../../core/rendering/trace_finish.dart';
import '../../../../core/rendering/object_color.dart';
import '../../../../core/rendering/object_guides.dart';
import '../../../../core/rendering/color_work.dart';
import '../../../../core/rendering/voice_clock.dart';
import '../drawing_style.dart';
import '../narration/voice_schedule.dart';
import 'extract_parts.dart';
import 'placed_part.dart';
import 'time_drawing.dart';
import 'trace_image.dart';
import 'trace_part.dart';

export 'expand_trace.dart';

Future<({List<Graphic> layers, int count})> separateArtwork(
  GraphicPlan layer,
  ArtworkStore store,
  ProjectSettings settings,
  Map<String, dynamic> args,
  bool Function() current,
  SeparateObjects? visual, {
  bool balanceColor = false,
  TracePart? guide,
}) async {
  final source = layer.graphic;
  final mode = args['separate'];
  if (!{'local', 'visual'}.contains(mode) || args.containsKey('guide')) {
    throw const EditFailure('INVALID_TRACE_OPTIONS');
  }
  if (mode == 'visual' && visual == null) {
    throw const EditFailure('VISUAL_PERMISSION_REQUIRED');
  }
  if (settings.entrance != Entrance.handDrawn ||
      source.text != null ||
      (source.svg == null && rasterArtwork(source) == null) ||
      source.duration < .25 ||
      layer.exit != null ||
      [
        graphicSynchronizationKey,
        'FlutterConnection',
        traceOwnerKey,
        traceFinishKey,
      ].any(source.sourceJson.containsKey)) {
    throw const EditFailure('UNSUPPORTED_TRACE');
  }
  final (keep, color, limit) = traceOptions(settings, args);
  final auto = args['autoTiming'] == true;
  final fps = settings.videoRate.fps;
  final active = layer.voiceClock?.active ?? source.duration;
  final slots = auto
      ? 12
      : math.min(12, (active * fps / 2).floor() - (keep ? 1 : 0));
  if (slots < 1) throw const EditFailure('NARRATION_TOO_SHORT');
  final Parts parts = guide != null
      ? (size: layer.artwork.size, items: [guide])
      : await extractParts(
          layer.artwork,
          limit,
          slots,
          mode == 'visual' ? visual : null,
          current,
        );
  if (parts.items.isEmpty) throw const EditFailure('NO_OUTLINES');
  final finish = keep ? newId() : null;
  final plans = <GraphicPlan>[];
  var count = 0, total = 0.0;
  for (final (i, part) in parts.items.indexed) {
    if (!current()) throw const EditFailure('STALE_CONTEXT');
    final g = placedPart(
      source,
      part,
      parts.size,
      color,
      finish,
      i == 0 ? source.id : newId(),
    );
    final art = await store.load(g);
    final timed = timeDrawing(g, art, settings).graphic;
    count += part.paths.length;
    total += timed.duration;
    plans.add(GraphicPlan(timed, art, 0, timed.duration));
  }
  if (!current()) throw const EditFailure('STALE_CONTEXT');
  if (finish != null) {
    final original = source.copyWith(
      id: finish,
      name: source.name.endsWith(' · RGB') || source.svg != null
          ? source.name
          : '${source.name} · RGB',
      delay: 0,
      sourceJson: {
        ...source.sourceJson,
        traceFinishKey: true,
        colorSweepKey: true,
        objectColorKey: true,
        adaptiveColorKey: true,
      }..remove(voiceClockKey),
    );
    final size = layer.artwork.size;
    final seconds = _colorTimingWeight(
      total,
      fps,
      automatic: auto,
      balance: balanceColor,
      suggested: () =>
          suggestedColorSeconds(size, colorContours(original, size, plans)),
    );
    final timed = original.copyWith(duration: seconds);
    final finishLayer = layer.voiceClock == null
        ? timed
        : enableNarratedColor(timed);
    plans.add(GraphicPlan(finishLayer, layer.artwork, 0, seconds));
  }
  final schedule = VoiceSchedule(fps);
  if (!auto) {
    schedule.add(
      plans,
      layer.voiceClock?.spans ?? [(start: 0.0, end: source.duration)],
    );
  }
  final layers = [
    for (final p in plans) schedule.replacements[p.graphic.id] ?? p.graphic,
  ];
  layers[0] = layers.first.copyWith(delay: source.delay);
  return (layers: layers, count: count);
}

// VoiceSchedule normalizes these weights within the original cue. A new
// illustration reserves about a third to two fifths for color and texture.
double _colorTimingWeight(
  double ink,
  double fps, {
  required bool automatic,
  required bool balance,
  required double Function() suggested,
}) {
  if (automatic) return suggested();
  final weight = balance ? suggested().clamp(ink * .5, ink * .75) : ink * .18;
  return weight.clamp(2 / fps, 60.0);
}
