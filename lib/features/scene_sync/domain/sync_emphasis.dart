import 'dart:math' as math;
import 'dart:ui';

import '../../../core/document/domain/project.dart';
import '../../../core/rendering/graphic_transform.dart';
import '../../drawing/domain/drawing_geometry.dart';
import '../../drawing/domain/drawing_stroke.dart';
import 'sync_document.dart';
import 'sync_clearance.dart';

/// Geometry is content-relative. This conservative boundary never paints through
/// the selected region; uncertain collisions are surfaced, not silently forced.
class SyncEmphasisGeometry {
  const SyncEmphasisGeometry();
  static const defaultBlue = 0xff1565c0;
  static const lightBlue = 0xff90caf9;
  static const paddingFraction = .025;
  static const minPadding = 5.0;
  static const strokeWidth = 2.5;
  static const minAutomaticStrokeWidth = 1.5;
  static const minPointerLength = 18.0;
  static const pointerLengthFraction = .06;
  static const maxPointerLength = 36.0;
  static const maxClearanceScale = 3.0;

  Graphic? generate({
    required Graphic target,
    required SyncCue cue,
    required List<Graphic> neighbors,
    required Size canvas,
    required int background,
    BoardBackground boardBackground = BoardBackground.solid,
    double clearanceScale = 1,
    SyncInkClearance? inkClearance,
    double underlineInset = 0,
    bool straightUnderline = false,
    double penWidth = strokeWidth,
    List<Graphic> activeAccents = const [],
  }) {
    if (!cue.isEmphasis ||
        cue.emphasis == SyncEmphasis.none ||
        target.locked ||
        !target.visible ||
        cue.region.length != 4 ||
        !clearanceScale.isFinite ||
        clearanceScale <= 0 ||
        clearanceScale > maxClearanceScale ||
        !penWidth.isFinite ||
        penWidth < minAutomaticStrokeWidth ||
        penWidth > strokeWidth ||
        !underlineInset.isFinite ||
        underlineInset < 0 ||
        underlineInset > .3) {
      return null;
    }
    final r = cue.region;
    final whole = r[0] == 0 && r[1] == 0 && r[2] == 1 && r[3] == 1;
    final mask = inkClearance?.masks[target.id];
    if (r.any((v) => !v.isFinite || v < 0 || v > 1) ||
        r[2] <= r[0] ||
        r[3] <= r[1] ||
        (!whole && mask == null)) {
      return null;
    }
    // Internal regions require prepared full-artwork coverage. A model region
    // alone never proves lettering or enclosed white fills are clear.
    final protected = whole
        ? mask?.paintedBounds ?? const Rect.fromLTRB(0, 0, 1, 1)
        : Rect.fromLTRB(r[0], r[1], r[2], r[3]);
    final content = Rect.fromLTRB(
      target.x + target.width * protected.left,
      target.y + target.height * protected.top,
      target.x + target.width * protected.right,
      target.y + target.height * protected.bottom,
    );
    final gap = math.max(
      penWidth / 2 + .5,
      math.max(
            minPadding,
            math.min(content.width, content.height) * paddingFraction,
          ) *
          clearanceScale,
    );
    final rect = content.inflate(gap);
    final tool = switch (cue.emphasis) {
      SyncEmphasis.underline =>
        straightUnderline ? DrawingTool.line : DrawingTool.singleUnderline,
      SyncEmphasis.ring => DrawingTool.ellipse,
      SyncEmphasis.corners => DrawingTool.corners,
      SyncEmphasis.pointer => DrawingTool.arrow,
      SyncEmphasis.none => DrawingTool.select,
    };
    // Ellipses cut rectangular corners. Expand so the whole content rectangle
    // fits inside, including descenders and version-card text.
    final ringRect = Rect.fromCenter(
      center: rect.center,
      width: rect.width * math.sqrt2,
      height: rect.height * math.sqrt2,
    );
    final area = cue.emphasis == SyncEmphasis.ring ? ringRect : rect;
    final pointerLength = (content.width * pointerLengthFraction).clamp(
      minPointerLength,
      maxPointerLength,
    );
    final a = cue.emphasis == SyncEmphasis.pointer
        ? Offset(content.right + gap + pointerLength, content.center.dy)
        : cue.emphasis == SyncEmphasis.underline
        ? Offset(
            content.left + content.width * underlineInset,
            content.bottom + gap,
          )
        : area.topLeft;
    final b = cue.emphasis == SyncEmphasis.pointer
        ? Offset(content.right + gap, content.center.dy)
        : cue.emphasis == SyncEmphasis.underline
        ? Offset(
            content.right - content.width * underlineInset,
            content.bottom + gap,
          )
        : area.bottomRight;
    final luminance =
        .2126 * ((background >> 16) & 255) +
        .7152 * ((background >> 8) & 255) +
        .0722 * (background & 255);
    final lightInk = switch (boardBackground) {
      BoardBackground.black ||
      BoardBackground.green ||
      BoardBackground.chalk ||
      BoardBackground.blueprint ||
      BoardBackground.dark => true,
      BoardBackground.solid => luminance < 100,
      _ => false,
    };
    final generated = DrawingGeometry.graphic(
      DrawingStroke(
        tool: tool,
        style: DrawingStyle(
          color: lightInk ? lightBlue : defaultBlue,
          width: penWidth,
        ),
        points: [a, b],
      ),
      name: target.name,
    );
    final rotatedCenter = rotatePoint(
      generated.rect.center,
      target.rect.center,
      target.rotation,
    );
    final result = generated.copyWith(
      id: cue.id,
      rotation: target.rotation,
      x: rotatedCenter.dx - generated.width / 2,
      y: rotatedCenter.dy - generated.height / 2,
      duration: cue.duration,
      sourceJson: freezeSource({
        ...generated.sourceJson,
        graphicSyncKey: {
          'version': syncFormatVersion,
          'generated': true,
          'targetId': target.id,
          'cue': cue.toJson(),
        },
      }),
    );
    final bounds = graphicBounds(result);
    if (!(Offset.zero & canvas).contains(bounds.topLeft) ||
        !(Offset.zero & canvas).contains(bounds.bottomRight)) {
      return null;
    }
    final geometry = DrawingGeometry.fromStroke(
      DrawingStroke(
        tool: tool,
        style: DrawingStyle(width: penWidth),
        points: [a, b],
      ),
      includeSvgData: false,
    );
    final metrics = geometry.path.computeMetrics().toList();
    // Sample only during preparation, never during playback. Reject points
    // entering adjacent element boxes or the protected target sub-region.
    for (final metric in metrics) {
      final samples = math.max(80, metric.length.ceil());
      for (var i = 0; i <= samples; i++) {
        final tangent = metric.getTangentForOffset(metric.length * i / samples);
        if (tangent == null) continue;
        final local = tangent.position;
        if (content.inflate(penWidth / 2).contains(local)) return null;
        final point = rotatePoint(local, target.rect.center, target.rotation);
        if (!whole &&
            mask!.intersects(target, point, penWidth / 2, internal: true)) {
          return null;
        }
        if (activeAccents.any(
          (g) => graphicContains(g, point, inflate: penWidth / 2),
        )) {
          return null;
        }
        if (neighbors.any(
          (g) =>
              g.visible &&
              g.id != target.id &&
              !(g.sourceJson[graphicSyncKey] is Map &&
                  (g.sourceJson[graphicSyncKey] as Map)['generated'] == true) &&
              (inkClearance?.intersects(g, point, penWidth / 2) ??
                  graphicContains(g, point, inflate: penWidth / 2)),
        )) {
          return null;
        }
      }
    }
    return result;
  }
}
