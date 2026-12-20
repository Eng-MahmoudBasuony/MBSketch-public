import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/board_motion.dart';
import '../narration/video_script.dart';
import 'focus_cue.dart';

/// Frame the current phrase, including the full swept envelope of a file.
/// Carried context may extend offscreen. Every newly drawn link stays visible.
Rect detailFrame(Scene scene, List<ScriptLine> lines, FocusCue cue) {
  final start = lines.take(cue.line).fold<int>(0, (n, l) => n + l.layers);
  final active = scene.graphics
      .skip(start)
      .take(lines[cue.line].layers)
      .where((g) => g.visible && !g.staticCarry);
  final all = scene.graphics
      .map((g) => g.rect)
      .reduce((a, b) => a.expandToInclude(b));
  if (active.isEmpty) return all;
  var bounds = active.first.rect;
  for (final g in active) {
    bounds = bounds.expandToInclude(g.rect);
    final route = g.route;
    if (route == null) continue;
    final from = scene.graphics.where((n) => n.id == route.$1).singleOrNull;
    final to = scene.graphics.where((n) => n.id == route.$2).singleOrNull;
    if (from == null || to == null || g.rotation != 0) return all;
    // Both endpoints must remain recognizable even at peak zoom.
    for (final device in [from, to]) {
      final core = Rect.fromCenter(
        center: device.rect.center,
        width: device.width * .5,
        height: device.height * .5,
      );
      bounds = bounds.expandToInclude(core);
    }
    final high = g.sourceJson[boardArrowKey] == true;
    Offset dock(double t) =>
        transferPosition(from.rect, to.rect, t, above: high);
    final a = dock(0), b = dock(1);
    final shift = Offset.lerp(from.rect.center, to.rect.center, .5)!;
    final lift = Offset(shift.dx, g.rect.center.dy) - dock(.5);
    // The eased dock position and the lift both have coefficients in [0,1].
    final span = Rect.fromPoints(a, b);
    final sweep = span.expandToInclude(span.shift(lift));
    bounds = bounds.expandToInclude(
      Rect.fromCenter(
        center: sweep.center,
        width: sweep.width + g.width * .88,
        height: sweep.height + g.height * .88,
      ),
    );
  }
  return bounds;
}
