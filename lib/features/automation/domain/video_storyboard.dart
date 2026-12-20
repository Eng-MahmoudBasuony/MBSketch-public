import '../../../core/rendering/pen_pacing.dart';
import 'validated_path.dart';
import 'tracing/storyboard_sketch.dart';
import '../../../core/document/domain/project.dart';
import '../../../core/rendering/letter_strokes.dart';
import 'drawing_style.dart';
import 'video_style.dart';
import 'storyboard_ink.dart';
import 'storyboard_reference.dart';

/// A bounded storyboard. Accept only text, local strokes and validated images.
final class VideoStoryboard {
  static const invalid = EditFailure('INVALID_STORYBOARD');
  static const maxScenes = 12;
  static const maxLayers = 24;
  static const maxPath = StoryboardSketch.maxPath;

  DoodleProject build(
    DoodleProject source,
    List scenes, {
    InkStyle? style,
    PenInk? penInk,
  }) {
    final settings = style?.apply(source.settings) ?? source.settings;
    final ink = StoryboardInk(
      style,
      pacePaths: penInk != null || settings.retainPressureInk,
    );
    if (source.scenes.length != 1 ||
        source.music != null ||
        source.outputVariants.isNotEmpty ||
        source.scenes.single.graphics.isNotEmpty ||
        source.scenes.single.audioClips.isNotEmpty ||
        source.scenes.single.cameras.isNotEmpty ||
        source.scenes.single.holdDuration != 0) {
      throw const EditFailure('EMPTY_PROJECT_REQUIRED');
    }
    if (scenes.isEmpty || scenes.length > maxScenes) throw invalid;
    final canvas = source.settings.size;
    final result = <Scene>[];
    for (final row in scenes) {
      if (row is! Map || row.length != 4 || row['layers'] is! List) {
        throw invalid;
      }
      final layers = row['layers'] as List;
      if (layers.isEmpty || layers.length > maxLayers) throw invalid;
      final graphics = <Graphic>[];
      for (final (index, layer) in layers.indexed) {
        try {
          graphics.add(_layer(layer, canvas.width, canvas.height, ink));
        } on EditFailure catch (e) {
          throw EditFailure(
            '${e.code}: scene ${result.length + 1}, layer ${index + 1}',
          );
        }
      }
      final zoom = _number(row['zoom'], 1, 1.25);
      final base = result.isEmpty ? source.scenes.single : Scene();
      result.add(
        base.copyWith(
          name: _text(row['name'], 80),
          holdDuration: _number(row['hold'], 0, 10),
          graphics: graphics,
          cameras: [
            if (zoom > 1)
              CameraMove(
                fromX: canvas.width / 2,
                toX: canvas.width / 2,
                fromY: canvas.height / 2,
                toY: canvas.height / 2,
                fromZoom: zoom,
                toZoom: 1,
                end: graphics.first.duration,
                ease: CameraEase.easeOut,
              ),
          ],
        ),
      );
    }
    return source.copyWith(
      scenes: result,
      settings: penInk == null
          ? settings
          : settings.copyWith(
              entrance: Entrance.handDrawn,
              retainPressureInk: true,
              penInk: penInk,
            ),
    );
  }

  Graphic _layer(dynamic row, double width, double height, StoryboardInk ink) {
    if (row is! Map) throw invalid;
    final sketch = row['kind'] == StoryboardSketch.kind;
    if (row.length != (sketch ? 10 : 8)) throw invalid;
    final x = _number(row['x'], 0, width);
    final y = _number(row['y'], 0, height);
    final w = _number(row['width'], 1, width - x);
    final h = _number(row['height'], 1, height - y);
    final input = _text(row['color'], 7);
    if (!RegExp(r'^#[a-fA-F0-9]{6}$').hasMatch(input)) throw invalid;
    final seconds = _number(row['seconds'], .1, 15);
    if (sketch) {
      final name = _text(row['value'], 80);
      return StoryboardSketch.build(row, name, x, y, w, h, seconds, input);
    }
    if (StoryboardReference.kinds.contains(row['kind']) &&
        row['value'] is StoryboardReference) {
      return (row['value'] as StoryboardReference).place(x, y, w, h, seconds);
    }
    final color = ink.color(input);
    final drawing = row['kind'] == 'path';
    if (!drawing && row['kind'] != 'text') throw invalid;
    final value = _text(row['value'], drawing ? maxPath : 120);
    if (drawing) validatePath(value, w, h);
    if (!drawing && (h < 12 || h > 150)) throw invalid;
    return Graphic(
      sourceJson: drawing
          ? {if (ink.pacePaths) penPacingKey: true}
          : const {writingKey: automaticGuide},
      name: drawing ? 'Path' : value,
      x: x,
      y: y,
      width: w,
      height: h,
      color: 0xff000000 | int.parse(color.substring(1), radix: 16),
      duration: seconds,
      text: drawing ? null : value,
      fontSize: h / 1.35,
      svg: drawing
          ? '<svg xmlns="http://www.w3.org/2000/svg" data-mbsketch-reveal="centerline" viewBox="0 0 $w $h">'
                '<path d="${ink.path(value, w, h)}" stroke="$color" stroke-width="${ink.style?.width ?? 3.5}" fill="none" '
                'stroke-linecap="round" stroke-linejoin="round"/></svg>'
          : null,
    );
  }

  String _text(dynamic v, int max) {
    if (v is! String || v.length > max || v.trim().isEmpty) throw invalid;
    return v.trim();
  }

  double _number(dynamic v, double min, double max) {
    if (v is! num || !v.isFinite || v < min || v > max) throw invalid;
    return v.toDouble();
  }
}
