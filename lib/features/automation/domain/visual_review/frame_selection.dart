import '../../../../core/document/domain/board_action.dart';
import '../../../../core/rendering/timeline.dart';

/// Export frame numbers are zero based. Scene and layer numbers are one based.
final class ReviewFrames {
  ReviewFrames(this.plan, List warnings) {
    for (final (i, segment) in plan.segments.indexed) {
      final clock = plan.exportClock.scenes[i];
      final scene = segment.plan;
      final start = clock.contentStartFrame;
      final last = clock.endFrame - 1;
      int at(double t) => (start + ((t - clock.localOffset(fps)) * fps).round())
          .clamp(start, last);
      void mark(int frame, String event, {bool key = false}) {
        final n = frame.clamp(start, last);
        (events[n] ??= <String>{}).add(event);
        if (key) overview.add(n);
      }

      void sequence(double t, String event) {
        for (final delta in [-1, 0, 1]) {
          mark(at(t) + delta, event);
        }
      }

      mark(start, 'start');
      mark(last, 'end', key: true);
      for (final move in scene.scene.cameras.where(
        (m) => m.enabled && m.toZoom > m.fromZoom,
      )) {
        mark(at(move.end), 'zoom', key: true);
      }
      for (final layer in scene.graphics) {
        if (layer.graphic.staticCarry) continue;
        final middle = layer.start + layer.duration / 2;
        if (layer.graphic.route != null) {
          sequence(middle, 'transfer');
          mark(at(middle), 'transfer', key: true);
        } else {
          mark(at(middle), layer.objectColor != null ? 'color' : 'drawing');
        }
        final flight = layer.transfer;
        if (flight != null) sequence((flight.lift + flight.end) / 2, 'lift');
        mark(
          at(layer.start + layer.duration) - 1,
          layer.objectColor != null ? 'colorEnd' : 'layerEnd',
        );
      }
      for (final clip in scene.scene.audioClips) {
        mark(at(clip.start + clip.duration / 2), 'speech', key: true);
      }
      for (final issue in warnings.where((e) => e['scene'] == i + 1)) {
        final n = ((issue['seconds'] as num) * fps).round();
        mark(n, 'warning', key: true);
        mark(n - 1, 'warning');
        mark(n + 1, 'warning');
      }
    }
  }

  final ProjectPlan plan;
  final events = <int, Set<String>>{};
  final overview = <int>{};
  double get fps => plan.project.settings.videoRate.fps;
  List<int> sorted(bool all) => (all ? events.keys : overview).toList()..sort();

  int sceneIndex(int frame) => plan.exportClock.scenes.indexWhere(
    (c) => frame >= c.contentStartFrame && frame < c.endFrame,
  );

  Map<String, Object> describe(int frame) {
    final i = sceneIndex(frame);
    final clock = plan.exportClock.scenes[i];
    final scene = plan.segments[i].plan;
    // Match the exporter's completed final picture, even on one-frame scenes.
    final local =
        (frame - clock.contentStartFrame) / fps + clock.localOffset(fps);
    final t = frame == clock.endFrame - 1
        ? scene.duration
        : local.clamp(0.0, scene.duration);
    final line = scene.scene.audioClips.indexWhere(
      (clip) => t >= clip.start && t < clip.start + clip.duration,
    );
    final script = scene.scene.sourceJson['MBSketchScriptV1'];
    return {
      'frame': frame,
      'scene': i + 1,
      'seconds': frame / fps,
      'events': events[frame]?.toList() ?? [],
      if (line >= 0 && script is List && line < script.length)
        'narration': script[line],
      'layers': [
        for (final (index, layer) in scene.graphics.indexed)
          if (layer.start <= t + 1e-6 || layer.graphic.staticCarry)
            {
              'layer': index + 1,
              'name': layer.graphic.name,
              'drawing': !layer.graphic.preDrawn && layer.playbackEnd > t,
            },
      ],
    };
  }
}
