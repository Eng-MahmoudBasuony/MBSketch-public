import 'dart:math' as math;
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart';

import '../../../core/document/domain/project.dart';
import '../../../core/document/domain/raster_artwork.dart';
import '../../../core/rendering/svg_contours.dart';
import '../../../core/rendering/svg_wpf_joins.dart';
import 'drawing_stroke.dart';
import 'drawing_presets.dart';
import 'editable_drawing.dart';

/// One geometry drives the draft preview and the saved SVG centerline.
class DrawingGeometry {
  DrawingGeometry._(this.path, this.data);
  final Path path;
  final String data;

  static DrawingGeometry fromStroke(
    DrawingStroke stroke, {
    bool includeSvgData = true,
  }) {
    final p = Path();
    final d = includeSvgData ? StringBuffer() : null;
    var cursor = Offset.zero;
    final options = stroke.options;
    final sourceRect = stroke.points.length >= 2
        ? Rect.fromPoints(stroke.points.first, stroke.points.last)
        : Rect.zero;
    Offset transform(Offset a) =>
        options.reverse ? sourceRect.center * 2 - a : a;
    String n(double v) => v.toStringAsFixed(4);
    void move(Offset a) {
      cursor = a;
      a = transform(a);
      p.moveTo(a.dx, a.dy);
      d?.write('M${n(a.dx)} ${n(a.dy)}');
    }

    void line(Offset a) {
      cursor = a;
      a = transform(a);
      p.lineTo(a.dx, a.dy);
      d?.write('L${n(a.dx)} ${n(a.dy)}');
    }

    void quad(Offset a, Offset b) {
      p.quadraticBezierTo(a.dx, a.dy, b.dx, b.dy);
      d?.write('Q${n(a.dx)} ${n(a.dy)} ${n(b.dx)} ${n(b.dy)}');
    }

    void cubic(Offset a, Offset b, Offset c) {
      if (options.curvature != 1) {
        final chord = c - cursor;
        final first = cursor + chord / 3;
        final second = cursor + chord * (2 / 3);
        a = first + (a - first) * options.curvature;
        b = second + (b - second) * options.curvature;
      }
      cursor = c;
      a = transform(a);
      b = transform(b);
      c = transform(c);
      p.cubicTo(a.dx, a.dy, b.dx, b.dy, c.dx, c.dy);
      d?.write(
        'C${n(a.dx)} ${n(a.dy)} ${n(b.dx)} ${n(b.dy)} ${n(c.dx)} ${n(c.dy)}',
      );
    }

    final points = stroke.points;
    if (points.length < 2) return DrawingGeometry._(p, '');
    final a = points.first, b = points.last;
    final rect = Rect.fromPoints(a, b);
    switch (stroke.tool) {
      case DrawingTool.select:
        break;
      case DrawingTool.freehand:
        final smooth = getStrokePoints(
          points.map((p) => PointVector(p.dx, p.dy)).toList(),
          options: StrokeOptions(
            size: stroke.style.width,
            thinning: 0,
            streamline: .35,
            simulatePressure: false,
            isComplete: true,
          ),
        ).map((p) => p.point as Offset).toList();
        move(a);
        for (var i = 1; i < smooth.length - 1; i++) {
          quad(smooth[i], (smooth[i] + smooth[i + 1]) / 2);
        }
        line(b);
      case DrawingTool.line:
        move(a);
        line(b);
      case DrawingTool.arrow:
        move(a);
        line(b);
        final delta = b - a, length = delta.distance;
        if (length > .001) {
          final direction = delta / length;
          final head = math.min(
            length * .35,
            math.max(12.0, stroke.style.width * 3) * options.headScale,
          );
          final normal = Offset(-direction.dy, direction.dx);
          move(b - direction * head + normal * head * .5);
          line(b);
          line(b - direction * head - normal * head * .5);
        }
      case DrawingTool.rectangle:
        move(rect.topLeft);
        line(rect.topRight);
        line(rect.bottomRight);
        line(rect.bottomLeft);
        p.close();
        d?.write('Z');
      case DrawingTool.doubleUnderline:
      case DrawingTool.flourish:
      case DrawingTool.scribble:
      case DrawingTool.curvedArrow:
      case DrawingTool.emphasis:
      case DrawingTool.singleUnderline:
      case DrawingTool.wavyUnderline:
      case DrawingTool.zigzag:
      case DrawingTool.hatching:
      case DrawingTool.ovalRing:
      case DrawingTool.bracket:
      case DrawingTool.checkmark:
      case DrawingTool.cross:
      case DrawingTool.spiral:
      case DrawingTool.corners:
      case DrawingTool.underbrace:
        DrawingPresets.trace(
          stroke.tool,
          rect,
          headScale: options.headScale,
          move: move,
          line: line,
          cubic: cubic,
        );
      case DrawingTool.ellipse:
        final c = rect.center, rx = rect.width / 2, ry = rect.height / 2;
        const k = .5522847498307936;
        move(Offset(c.dx + rx, c.dy));
        cubic(
          Offset(c.dx + rx, c.dy + ry * k),
          Offset(c.dx + rx * k, c.dy + ry),
          Offset(c.dx, c.dy + ry),
        );
        cubic(
          Offset(c.dx - rx * k, c.dy + ry),
          Offset(c.dx - rx, c.dy + ry * k),
          Offset(c.dx - rx, c.dy),
        );
        cubic(
          Offset(c.dx - rx, c.dy - ry * k),
          Offset(c.dx - rx * k, c.dy - ry),
          Offset(c.dx, c.dy - ry),
        );
        cubic(
          Offset(c.dx + rx * k, c.dy - ry),
          Offset(c.dx + rx, c.dy - ry * k),
          Offset(c.dx + rx, c.dy),
        );
        p.close();
        d?.write('Z');
    }
    return DrawingGeometry._(p, d?.toString() ?? '');
  }

  /// Recolor only our single-path centerline artwork. Geometry and placement
  /// stay byte-for-byte intact; imported multicolor artwork is never rewritten.
  static Graphic withColor(Graphic graphic, int color) {
    final svg = graphic.svg;
    if (graphic.locked ||
        !graphic.visible ||
        graphic.sourceJson[rasterArtworkKey] is Map ||
        svg == null ||
        !_centerlineMarker.hasMatch(svg) ||
        '<path '.allMatches(svg).length != 1 ||
        color < 0 ||
        color > 0xffffffff) {
      return graphic;
    }
    final stroke = RegExp(r'stroke="#[0-9a-fA-F]{6}"');
    if (stroke.allMatches(svg).length != 1) return graphic;
    final rgb = (color & 0xffffff).toRadixString(16).padLeft(6, '0');
    final updated = svg.replaceFirst(stroke, 'stroke="#$rgb"');
    if (updated == svg) return graphic;
    final descriptor = EditableDrawing.of(graphic);
    return graphic.copyWith(
      svg: updated,
      sourceJson: descriptor == null
          ? graphic.sourceJson
          : freezeSource({
              ...graphic.sourceJson,
              EditableDrawing.key: {...descriptor.toJson(), 'color': color},
            }),
    );
  }

  static bool canEditStyle(Graphic graphic) => styleOf(graphic) != null;

  // Eligibility is queried by the toolbar and inspector during selection.
  // Graphic is immutable; weak identity keys retain neither old documents nor
  // large SVG strings. The record also caches a conservative null result.
  static final _styles = Expando<({DrawingStyle? style})>();
  // Preserve the full-source literal match, including legacy marker locations.
  // A compiled pattern avoids Dart's repeated substring comparison on large SVGs.
  static final _centerlineMarker = RegExp(
    RegExp.escape('data-mbsketch-reveal="centerline"'),
  );

  /// Recognize the single-path format emitted by our pen without interpreting
  /// arbitrary imported SVG styles or rewriting their artwork.
  static DrawingStyle? styleOf(Graphic graphic) {
    // A retained original SVG is a compatibility/Undo source. The active image
    // cannot be recolored by changing that hidden vector's stroke attributes.
    if (graphic.locked ||
        !graphic.visible ||
        graphic.svg == null ||
        graphic.sourceJson[rasterArtworkKey] is Map) {
      return null;
    }
    return (_styles[graphic] ??= (style: _readStyle(graphic.svg!))).style;
  }

  static DrawingStyle? _readStyle(String svg) {
    if (!_centerlineMarker.hasMatch(svg) ||
        '<path '.allMatches(svg).length != 1 ||
        RegExp(r'<path d="[^"]+"').allMatches(svg).length != 1) {
      return null;
    }
    final colors = RegExp(r'stroke="#([0-9a-fA-F]{6})"')
        .allMatches(svg)
        .toList();
    final widths = RegExp(r'stroke-width="([0-9.]+)"').allMatches(svg).toList();
    if (colors.length != 1 || widths.length != 1) return null;
    final width = double.tryParse(widths.single.group(1)!);
    if (width == null || !width.isFinite || width < 1 || width > 24) {
      return null;
    }
    return DrawingStyle(
      color: 0xff000000 | int.parse(colors.single.group(1)!, radix: 16),
      width: width,
    );
  }

  static Graphic withWidth(Graphic graphic, double width) {
    final style = styleOf(graphic);
    if (style == null ||
        !width.isFinite ||
        width < 1 ||
        width > 24 ||
        style.width == width) {
      return graphic;
    }
    final descriptor = EditableDrawing.of(graphic);
    return graphic.copyWith(
      svg: graphic.svg!.replaceFirst(
        RegExp(r'stroke-width="[0-9.]+"'),
        'stroke-width="$width"',
      ),
      sourceJson: descriptor == null
          ? graphic.sourceJson
          : freezeSource({
              ...graphic.sourceJson,
              EditableDrawing.key: {...descriptor.toJson(), 'width': width},
            }),
    );
  }

  /// Use the engine's existing settled bounds, so importing, moving and
  /// reopening the graphic cannot shift or rescale the user's stroke.
  static Graphic graphic(DrawingStroke stroke, {required String name}) {
    final geometry = fromStroke(stroke);
    final bounds = geometry.path.getBounds().inflate(stroke.style.width / 2);
    final rgb = (stroke.style.color & 0xffffff)
        .toRadixString(16)
        .padLeft(6, '0');
    final svg =
        '<svg xmlns="http://www.w3.org/2000/svg" data-mbsketch-reveal="centerline" width="${math.max(1.0, bounds.width)}" height="${math.max(1.0, bounds.height)}" viewBox="${bounds.left} ${bounds.top} ${math.max(1.0, bounds.width)} ${math.max(1.0, bounds.height)}">'
        '<path d="${geometry.data}" fill="none" stroke="#$rgb" stroke-width="${stroke.style.width}" stroke-linecap="round" stroke-linejoin="round"/></svg>';
    Rect? painted;
    SvgContours.parse(
      svg,
      settledPaintSource: resolveWpfStraightJoins(svg),
      onBounds: (_, b) => painted = painted?.expandToInclude(b) ?? b,
    );
    final actual = painted ?? (Offset.zero & bounds.size);
    return Graphic(
      name: name,
      sourceJson:
          stroke.points.length >= 2 && EditableDrawing.supports(stroke.tool)
          ? freezeSource({
              EditableDrawing.key: EditableDrawing(stroke).toJson(),
            })
          : const {},
      svg: svg,
      x: bounds.left + actual.left,
      y: bounds.top + actual.top,
      width: actual.width,
      height: actual.height,
    );
  }
}

/// Committing is separate from the lightweight persisted descriptor.
extension EditableDrawingGeometry on EditableDrawing {
  Graphic apply(Graphic graphic, DrawingShapeOptions options) {
    options = options.bounded;
    if (graphic.locked ||
        (options.curvature == stroke.options.curvature &&
            options.headScale == stroke.options.headScale &&
            options.reverse == stroke.options.reverse)) {
      return graphic;
    }
    // SVG is produced once on Apply, never on pointer/slider updates.
    final generated = DrawingGeometry.graphic(
      withOptions(options),
      name: graphic.name,
    );
    return graphic.copyWith(
      svg: generated.svg,
      sourceJson: freezeSource({
        ...graphic.sourceJson,
        EditableDrawing.key: generated.sourceJson[EditableDrawing.key],
      }),
    );
  }
}
