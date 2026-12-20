import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../core/rendering/timeline.dart';
import '../../../core/rendering/pen_pacing.dart';
import '../domain/drawing_style.dart';
import '../domain/narration/narration_services.dart';

/// Each tile shows the settled layer with one pen run highlighted.
/// Only transient pixels and numeric indices leave the editor.
class VisualSheet {
  VisualSheet(this.png, this.targets);
  final Uint8List png;
  final List<Target> targets;
  static const maxTiles = 100;
  static const tile = 200;

  static Future<VisualSheet> render(List<GraphicPlan> layers) async {
    if (layers.isEmpty || layers.length > maxTiles) {
      throw const EditFailure('VISUAL_SCENE_LIMIT');
    }
    final cells = <({GraphicPlan layer, int stroke})>[];
    for (final layer in layers) {
      final count = layer.artwork.penStrokes.length;
      final paced =
          count > 1 &&
          (layer.pacing ?? PenPacing.build(layer.graphic, layer.artwork)) !=
              null;
      final runs = paced && count <= maxTiles ~/ layers.length ? count : 1;
      for (var i = 0; i < runs; i++) {
        cells.add((layer: layer, stroke: runs == 1 ? 0 : i + 1));
      }
    }
    final cols = math.sqrt(cells.length).ceil();
    final rows = (cells.length / cols).ceil();
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final targets = <Target>[];
    for (final (i, cell) in cells.indexed) {
      targets.add((
        id: cell.layer.graphic.id,
        stroke: math.max(1, cell.stroke),
      ));
      canvas.save();
      canvas.translate(
        (i % cols) * tile.toDouble(),
        (i ~/ cols) * tile.toDouble(),
      );
      _draw(canvas, cell.layer, cell.stroke, i + 1);
      canvas.restore();
    }
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(cols * tile, rows * tile);
      try {
        final bytes = await image.toByteData(format: ImageByteFormat.png);
        return VisualSheet(Uint8List.sublistView(bytes!), targets);
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
    }
  }

  static void _draw(Canvas canvas, GraphicPlan layer, int stroke, int number) {
    final art = layer.artwork;
    final scale = 168 / art.size.longestSide;
    if (!scale.isFinite || scale <= 0) {
      throw const EditFailure('INVALID_VISUAL_LAYER');
    }
    canvas.clipRect(const Rect.fromLTWH(0, 0, 198, 198));
    canvas.drawColor(const Color(0xff676973), BlendMode.src);
    final label =
        ParagraphBuilder(ParagraphStyle(fontFamily: 'Noto Sans', fontSize: 17))
          ..pushStyle(TextStyle(color: const Color(0xffffffff)))
          ..addText('$number');
    final text = label.build()..layout(const ParagraphConstraints(width: 90));
    canvas.drawParagraph(text, const Offset(5, 1));
    text.dispose();
    canvas.translate(
      99 - art.size.width * scale / 2,
      109 - art.size.height * scale / 2,
    );
    canvas.scale(scale);
    canvas.drawPicture(art.picture);
    if (stroke == 0) return;
    final metric = art.metrics[art.penStrokes[stroke - 1].id.abs() - 1];
    final path = metric.extractPath(0, metric.length);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xffff3156)
        ..strokeWidth = 4 / scale,
    );
  }
}
