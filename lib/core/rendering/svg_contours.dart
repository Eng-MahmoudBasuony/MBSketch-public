import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:vector_math/vector_math_64.dart';
import 'package:path_drawing/path_drawing.dart';
import 'package:xml/xml.dart';

import 'svg_style.dart';
import 'svg_line_bounds.dart';
import 'svg_dashed_line_bounds.dart';
import 'svg_dashed_path_bounds.dart';
import 'svg_rect_bounds.dart';
import 'svg_path_bounds.dart';
import 'svg_stroke_bounds.dart';
import 'svg_stroke_lengths.dart';
import 'svg_flattened_path.dart';
import 'svg_primitive_path.dart';
import 'svg_wpf_joins.dart';

/// SVG geometry remains vector throughout preview and export. Settled artwork
/// uses flutter_svg; this parser preserves document order for the drawing phase.
class SvgContours {
  /// Shared coordinate mapping for effect composition and stroke geometry.
  static Matrix4 transform(String? text) => _transform(text);
  static Matrix4 viewport(XmlElement root) => _viewport(root);
  static List<double> numbers(String? text) =>
      RegExp(r'[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][-+]?\d+)?')
          .allMatches(text ?? '')
          .map((m) => double.parse(m.group(0)!))
          .toList();
  static double n(XmlElement e, String key, [double fallback = 0]) =>
      numbers(e.getAttribute(key)).firstOrNull ?? fallback;
  static (List<ui.Path>, List<String>) parse(
    String source, {
    void Function(ui.Rect geometryBounds, ui.Rect paintBounds)? onBounds,
    void Function(List<double> lengths)? onStrokeLengths,
    void Function(List<ui.Path?> clips)? onStrokeClips,
    bool resolveSettledBounds = true,
    bool paintedOnly = false,
    String? settledPaintSource,
  }) {
    if (onBounds != null && resolveSettledBounds) {
      final settled = settledPaintSource ?? resolveWpfStraightJoins(source);
      if (settled != source) {
        ui.Rect? painted, geometry;
        parse(
          settled,
          resolveSettledBounds: false,
          paintedOnly: paintedOnly,
          onBounds: (_, bounds) {
            painted = painted?.expandToInclude(bounds) ?? bounds;
          },
        );
        final original = parse(
          source,
          resolveSettledBounds: false,
          paintedOnly: paintedOnly,
          onStrokeLengths: onStrokeLengths,
          onStrokeClips: onStrokeClips,
          onBounds: (bounds, _) {
            geometry = geometry?.expandToInclude(bounds) ?? bounds;
          },
        );
        if (geometry != null && painted != null) onBounds(geometry!, painted!);
        return original;
      }
    }
    final doc = XmlDocument.parse(source);
    final root = doc.rootElement;
    final ids = {
      for (final e in doc.descendants.whereType<XmlElement>())
        if (e.getAttribute('id') != null) e.getAttribute('id')!: e,
    };
    final paths = <ui.Path>[], warnings = <String>{};
    final styles = SvgStyles(doc, warnings);
    void visit(
      XmlElement e,
      Matrix4 parent,
      Set<String> seen, {
      bool referenced = false,
      Map<String, String> inherited = const {},
      double parentOpacity = 1,
      ui.Size? parentViewport,
      double? viewportWidth,
      double? viewportHeight,
      bool viewportDimensionsSupported = true,
      ui.Path? inheritedClip,
    }) {
      final tag = e.name.local;
      if (!referenced &&
          [
            'defs',
            'clipPath',
            'mask',
            'symbol',
            'metadata',
            'title',
            'desc',
            'style',
          ].contains(tag)) {
        return;
      }
      final style = styles.resolve(e, inherited);
      if (style['display'] == 'none') return;
      final opacity =
          parentOpacity * (double.tryParse(style['opacity'] ?? '1') ?? 1);
      final visible =
          style['visibility'] != 'hidden' &&
          style['visibility'] != 'collapse' &&
          opacity > 0;
      final matrix = parent.clone()
        ..multiply(_transform(e.getAttribute('transform')));
      var activeClip = inheritedClip;
      var childViewport = parentViewport;
      if (tag == 'svg' || tag == 'symbol') {
        final view = numbers(e.getAttribute('viewBox'));
        final isRoot = e == root;
        double? dimension(String key, double? override) {
          if (!viewportDimensionsSupported) return null;
          if (override != null) return override;
          final reference = key == 'width'
              ? parentViewport?.width
              : parentViewport?.height;
          return _viewportLength(
            e.getAttribute(key),
            reference,
            fallback: isRoot
                ? (view.length == 4 ? view[key == 'width' ? 2 : 3] : null)
                : reference,
          );
        }

        final width = dimension('width', viewportWidth);
        final height = dimension('height', viewportHeight);
        final x = _viewportLength(
          e.getAttribute('x'),
          parentViewport?.width,
          fallback: 0,
        );
        final y = _viewportLength(
          e.getAttribute('y'),
          parentViewport?.height,
          fallback: 0,
        );
        matrix.translateByDouble(x ?? n(e, 'x'), y ?? n(e, 'y'), 0, 1);
        if (!isRoot) {
          if (width != null &&
              height != null &&
              width.isFinite &&
              height.isFinite) {
            if (width <= 0 || height <= 0) return;
            final overflow = style['overflow'] ?? 'hidden';
            if (overflow == 'hidden' || overflow == 'scroll') {
              final viewportClip =
                  (ui.Path()..addRect(ui.Rect.fromLTWH(0, 0, width, height)))
                      .transform(matrix.storage);
              activeClip = activeClip == null
                  ? viewportClip
                  : ui.Path.combine(
                      ui.PathOperation.intersect,
                      activeClip,
                      viewportClip,
                    );
            }
          } else {
            warnings.add(
              'Relative or implicit nested SVG viewport dimensions are not yet supported during stroke drawing.',
            );
          }
        }
        final mapping = _viewport(e, width: width, height: height);
        matrix.multiply(mapping);
        if (width != null && height != null && width > 0 && height > 0) {
          childViewport = ui.Size(
            width / mapping.entry(0, 0).abs(),
            height / mapping.entry(1, 1).abs(),
          );
        }
        if (e != root) {
          warnings.add(
            'Nested SVG viewport clipping requires reference validation; viewport bounds retained.',
          );
        }
      }
      final clipReference = style['clip-path'];
      if (clipReference != null && clipReference != 'none') {
        final id = RegExp(r'^url\(\s*#([^\s)]+)\s*\)$')
            .firstMatch(clipReference)
            ?.group(1);
        final definition = ids[id];
        final clip = definition == null
            ? null
            : _clipGeometry(
                definition,
                matrix,
                ids,
                viewport: childViewport,
                objectBounds:
                    definition.getAttribute('clipPathUnits') ==
                        'objectBoundingBox'
                    ? _objectBounds(e)
                    : null,
              );
        if (clip != null) {
          activeClip = activeClip == null
              ? clip
              : ui.Path.combine(ui.PathOperation.intersect, activeClip, clip);
        } else {
          warnings.add(
            'This SVG clip path is not yet supported during stroke drawing.',
          );
        }
      }
      if (style['clip-path'] != null ||
          style['mask'] != null ||
          style['filter'] != null) {
        warnings.add(
          'SVG clip/mask/filter requires reference validation during stroke drawing; viewport bounds retained.',
        );
      }
      if (e.attributes.any(
        (a) =>
            [
              'x',
              'y',
              'width',
              'height',
              'cx',
              'cy',
              'r',
              'rx',
              'ry',
            ].contains(a.name.local) &&
            a.value.contains('%') &&
            !((tag == 'svg' || tag == 'symbol' || tag == 'use') &&
                ['x', 'y', 'width', 'height'].contains(a.name.local) &&
                parentViewport != null),
      )) {
        warnings.add(
          'Percentage SVG geometry requires reference validation; viewport bounds retained.',
        );
      }
      ui.Path? p;
      switch (tag) {
        case 'path':
          final d = e.getAttribute('d');
          if (d != null && d.trim().isNotEmpty) p = parseSvgPathData(d);
        case 'rect':
          final r = ui.Rect.fromLTWH(
            n(e, 'x'),
            n(e, 'y'),
            n(e, 'width'),
            n(e, 'height'),
          );
          final rx = n(e, 'rx', n(e, 'ry')), ry = n(e, 'ry', rx);
          p = rx == 0 && ry == 0
              ? (ui.Path()
                  ..moveTo(r.left, r.top)
                  ..lineTo(r.right, r.top)
                  ..lineTo(r.right, r.bottom)
                  ..lineTo(r.left, r.bottom)
                  ..lineTo(r.left, r.top)
                  ..close())
              : (ui.Path()..addRRect(
                  ui.RRect.fromRectAndRadius(r, ui.Radius.elliptical(rx, ry)),
                ));
        case 'circle':
          final r = n(e, 'r');
          p = ui.Path()
            ..addOval(
              ui.Rect.fromCircle(
                center: ui.Offset(n(e, 'cx'), n(e, 'cy')),
                radius: r,
              ),
            );
        case 'ellipse':
          p = ui.Path()
            ..addOval(
              ui.Rect.fromCenter(
                center: ui.Offset(n(e, 'cx'), n(e, 'cy')),
                width: n(e, 'rx') * 2,
                height: n(e, 'ry') * 2,
              ),
            );
        case 'line':
          p = ui.Path()
            ..moveTo(n(e, 'x1'), n(e, 'y1'))
            ..lineTo(n(e, 'x2'), n(e, 'y2'));
        case 'polyline':
        case 'polygon':
          final a = numbers(e.getAttribute('points'));
          if (a.length >= 4) {
            p = ui.Path()..moveTo(a[0], a[1]);
            for (var i = 2; i + 1 < a.length; i += 2) {
              p.lineTo(a[i], a[i + 1]);
            }
            if (tag == 'polygon') p.close();
          }
        case 'use':
          final ref =
              (e.getAttribute('href') ??
                      e.getAttribute(
                        'href',
                        namespaceUri: 'http://www.w3.org/1999/xlink',
                      ) ??
                      '')
                  .replaceFirst('#', '');
          if (ids.containsKey(ref) && !seen.contains(ref)) {
            visit(
              ids[ref]!,
              matrix.clone()..translateByDouble(
                _viewportLength(
                      e.getAttribute('x'),
                      parentViewport?.width,
                      fallback: 0,
                    ) ??
                    n(e, 'x'),
                _viewportLength(
                      e.getAttribute('y'),
                      parentViewport?.height,
                      fallback: 0,
                    ) ??
                    n(e, 'y'),
                0,
                1,
              ),
              {...seen, ref},
              referenced: true,
              inherited: style,
              parentOpacity: opacity,
              inheritedClip: activeClip,
              parentViewport: parentViewport,
              viewportDimensionsSupported: ['width', 'height'].every((key) {
                final value = e.getAttribute(key);
                return value == null ||
                    _viewportLength(
                          value,
                          key == 'width'
                              ? parentViewport?.width
                              : parentViewport?.height,
                        ) !=
                        null;
              }),
              viewportWidth: e.getAttribute("width") == null
                  ? null
                  : _viewportLength(
                      e.getAttribute('width'),
                      parentViewport?.width,
                    ),
              viewportHeight: e.getAttribute("height") == null
                  ? null
                  : _viewportLength(
                      e.getAttribute('height'),
                      parentViewport?.height,
                    ),
            );
          }
        case 'text':
        case 'image':
          warnings.add(
            'SVG $tag is not available as drawable path geometry; convert it to outlines for matching stroke animation.',
          );
      }
      final hasPaint =
          ((style['fill'] ?? 'black') != 'none' &&
              (double.tryParse(style['fill-opacity'] ?? '1') ?? 1) > 0) ||
          ((style['stroke'] ?? 'none') != 'none' &&
              (double.tryParse(style['stroke-opacity'] ?? '1') ?? 1) > 0 &&
              (double.tryParse(style['stroke-width'] ?? '1') ?? 1) > 0);
      if (p != null && visible && (!paintedOnly || hasPaint)) {
        p.fillType = style['fill-rule'] == 'evenodd'
            ? ui.PathFillType.evenOdd
            : ui.PathFillType.nonZero;
        final flattenedData = tag == 'path'
            ? e.getAttribute('d')
            : (tag == 'circle' || tag == 'ellipse')
            ? svgEllipsePath(
                n(e, 'cx'),
                n(e, 'cy'),
                n(e, 'rx', n(e, 'r')),
                n(e, 'ry', n(e, 'r')),
              )
            : null;
        final flattened = flattenedData == null
            ? null
            : svgFlattenedPath(flattenedData, matrix, includeClosingEdge: true);
        final world = flattened?.$1 ?? p.transform(matrix.storage);
        world.fillType = p.fillType;
        // A move-only path has no rendered geometry and must not affect framing.
        if (world.computeMetrics().isNotEmpty) {
          paths.add(world);
          final metrics = world.computeMetrics().toList();
          onStrokeClips?.call(List.filled(metrics.length, activeClip));
          var explicit =
              flattened?.$2 ??
              (tag == 'path'
                  ? svgStrokeLengths(
                      e.getAttribute('d') ?? '',
                      matrix,
                      includeClosingEdge: true,
                    )
                  : <double>[]);
          if (tag == 'polygon' || tag == 'polyline') {
            final coordinates = numbers(e.getAttribute('points'));
            if (coordinates.length >= 4) {
              final open = ui.Path()..moveTo(coordinates[0], coordinates[1]);
              for (var i = 2; i + 1 < coordinates.length; i += 2) {
                open.lineTo(coordinates[i], coordinates[i + 1]);
              }
              if (tag == 'polygon') open.close();
              explicit = open
                  .transform(matrix.storage)
                  .computeMetrics()
                  .map((metric) => metric.length)
                  .toList();
            }
          }
          onStrokeLengths?.call(
            explicit.length == metrics.length
                ? explicit
                : metrics.map((m) => m.length).toList(),
          );
          var geometry = tag == 'path'
              ? svgPathBounds(e.getAttribute('d') ?? '', matrix)
              : world.getBounds();
          if (tag == 'ellipse' || tag == 'circle') {
            final rx = n(e, 'rx', n(e, 'r')),
                ry = n(e, 'ry', n(e, 'r')),
                cx = n(e, 'cx'),
                cy = n(e, 'cy');
            final centre = ui.Offset(
              matrix.entry(0, 0) * cx +
                  matrix.entry(0, 1) * cy +
                  matrix.entry(0, 3),
              matrix.entry(1, 0) * cx +
                  matrix.entry(1, 1) * cy +
                  matrix.entry(1, 3),
            );
            final ex = math.sqrt(
              math.pow(matrix.entry(0, 0) * rx, 2) +
                  math.pow(matrix.entry(0, 1) * ry, 2),
            );
            final ey = math.sqrt(
              math.pow(matrix.entry(1, 0) * rx, 2) +
                  math.pow(matrix.entry(1, 1) * ry, 2),
            );
            geometry = ui.Rect.fromCenter(
              center: centre,
              width: 2 * ex,
              height: 2 * ey,
            );
          }
          if (geometry != null) {
            var painted = geometry;
            final stroke = style['stroke'] ?? 'none';
            if (stroke != 'none' &&
                stroke != 'transparent' &&
                (double.tryParse(style['stroke-opacity'] ?? '1') ?? 1) > 0) {
              final width = numeric(style['stroke-width'], 1);
              final dx =
                  width /
                  2 *
                  math.sqrt(
                    math.pow(matrix.entry(0, 0), 2) +
                        math.pow(matrix.entry(0, 1), 2),
                  );
              final dy =
                  width /
                  2 *
                  math.sqrt(
                    math.pow(matrix.entry(1, 0), 2) +
                        math.pow(matrix.entry(1, 1), 2),
                  );
              painted = ui.Rect.fromLTRB(
                geometry.left - dx,
                geometry.top - dy,
                geometry.right + dx,
                geometry.bottom + dy,
              );
              var lineBounds =
                  tag == 'line' &&
                      (style['stroke-dasharray'] == null ||
                          style['stroke-dasharray'] == 'none') &&
                      (style['vector-effect'] == null ||
                          style['vector-effect'] == 'none')
                  ? svgLineBounds(
                      ui.Offset(n(e, 'x1'), n(e, 'y1')),
                      ui.Offset(n(e, 'x2'), n(e, 'y2')),
                      width,
                      style['stroke-linecap'] ?? 'butt',
                      matrix,
                    )
                  : null;
              final dash = style['stroke-dasharray'];
              final dashOffset = style['stroke-dashoffset'] ?? '0';
              if (tag == 'line' &&
                  lineBounds == null &&
                  dash != null &&
                  RegExp(r'^[0-9eE+.,\s-]+$').hasMatch(dash) &&
                  double.tryParse(dashOffset) != null &&
                  (style['vector-effect'] ?? 'none') == 'none') {
                lineBounds = svgDashedLineBounds(
                  ui.Offset(n(e, 'x1'), n(e, 'y1')),
                  ui.Offset(n(e, 'x2'), n(e, 'y2')),
                  width,
                  style['stroke-linecap'] ?? 'butt',
                  matrix,
                  numbers(dash),
                  double.parse(dashOffset),
                );
              }
              final rectBounds =
                  tag == 'rect' &&
                      n(e, 'rx') == 0 &&
                      n(e, 'ry') == 0 &&
                      n(e, 'width') > 0 &&
                      n(e, 'height') > 0 &&
                      width > 0 &&
                      (style['stroke-linejoin'] ?? 'miter') == 'miter' &&
                      numeric(style['stroke-miterlimit'], 4) >= math.sqrt(2) &&
                      (style['stroke-dasharray'] == null ||
                          style['stroke-dasharray'] == 'none') &&
                      (style['vector-effect'] == null ||
                          style['vector-effect'] == 'none')
                  ? svgMiterRectBounds(
                      ui.Rect.fromLTWH(
                        n(e, 'x'),
                        n(e, 'y'),
                        n(e, 'width'),
                        n(e, 'height'),
                      ),
                      width,
                      matrix,
                    )
                  : null;
              List<ui.Offset>? points;
              if (tag == 'polygon' || tag == 'polyline') {
                final values = numbers(e.getAttribute('points'));
                points = [
                  for (var index = 0; index + 1 < values.length; index += 2)
                    ui.Offset(values[index], values[index + 1]),
                ];
              }
              final vectorEffect = style['vector-effect'] ?? 'none';
              var strokeBounds =
                  width > 0 &&
                      const {'path', 'polygon', 'polyline'}.contains(tag) &&
                      vectorEffect == 'none' &&
                      (style['stroke-dasharray'] == null ||
                          style['stroke-dasharray'] == 'none')
                  ? svgStrokeBounds(
                      path: p,
                      transform: matrix,
                      width: width,
                      cap: style['stroke-linecap'] ?? 'butt',
                      join: style['stroke-linejoin'] ?? 'miter',
                      miterLimit: numeric(style['stroke-miterlimit'], 4),
                      pathData: tag == 'path'
                          ? e.getAttribute('d') ?? ''
                          : null,
                      polyline: points,
                      closed: tag == 'polygon',
                    )
                  : null;
              if (strokeBounds != null) {
                final settledBounds = svgStrokeBounds(
                  path: p,
                  transform: matrix,
                  width: svgSettledStrokeWidth(width, matrix),
                  cap: style['stroke-linecap'] ?? 'butt',
                  join: style['stroke-linejoin'] ?? 'miter',
                  miterLimit: numeric(style['stroke-miterlimit'], 4),
                  pathData: tag == 'path' ? e.getAttribute('d') ?? '' : null,
                  polyline: points,
                  closed: tag == 'polygon',
                  nonScaling: true,
                );
                if (settledBounds != null) {
                  strokeBounds = strokeBounds.expandToInclude(settledBounds);
                }
                painted = strokeBounds;
              }
              if (tag == 'path' &&
                  width > 0 &&
                  vectorEffect == 'none' &&
                  dash != null &&
                  RegExp(r'^[0-9eE+.,\s-]+$').hasMatch(dash) &&
                  double.tryParse(dashOffset) != null) {
                final dashedBounds = svgDashedPathBounds(
                  e.getAttribute('d') ?? '',
                  numbers(dash),
                  double.parse(dashOffset),
                  matrix,
                  width,
                  style['stroke-linecap'] ?? 'butt',
                  style['stroke-linejoin'] ?? 'miter',
                  numeric(style['stroke-miterlimit'], 4),
                );
                if (dashedBounds != null) {
                  strokeBounds = dashedBounds;
                  painted = (style['fill'] ?? 'black') == 'none'
                      ? dashedBounds
                      : dashedBounds.expandToInclude(geometry);
                }
              }
              if (rectBounds != null) painted = rectBounds;
              if (lineBounds != null) {
                // SVG lines have no fill area, including when fill is unspecified.
                painted = lineBounds;
              }
              // The settled SVG compiler transforms primitive coordinates
              // before applying a scalar pen. Affine bounds alone can miss
              // real pixels under nonuniform scale/shear (also for primitives).
              if (width > 0 &&
                  const {'line', 'rect', 'circle', 'ellipse'}.contains(tag) &&
                  vectorEffect == 'none' &&
                  (style['stroke-dasharray'] == null ||
                      style['stroke-dasharray'] == 'none')) {
                final settledWidth = svgSettledStrokeWidth(width, matrix);
                final ui.Rect? settled;
                if (tag == 'line') {
                  ui.Offset worldPoint(double x, double y) => ui.Offset(
                    matrix.entry(0, 0) * x +
                        matrix.entry(0, 1) * y +
                        matrix.entry(0, 3),
                    matrix.entry(1, 0) * x +
                        matrix.entry(1, 1) * y +
                        matrix.entry(1, 3),
                  );
                  settled = svgLineBounds(
                    worldPoint(n(e, 'x1'), n(e, 'y1')),
                    worldPoint(n(e, 'x2'), n(e, 'y2')),
                    settledWidth,
                    style['stroke-linecap'] ?? 'butt',
                    Matrix4.identity(),
                  );
                } else {
                  final x = n(e, 'x'), y = n(e, 'y');
                  final w = n(e, 'width'), h = n(e, 'height');
                  settled = svgStrokeBounds(
                    path: p,
                    transform: matrix,
                    width: settledWidth,
                    cap: style['stroke-linecap'] ?? 'butt',
                    join: style['stroke-linejoin'] ?? 'miter',
                    miterLimit: numeric(style['stroke-miterlimit'], 4),
                    nonScaling: true,
                    polyline:
                        tag == 'rect' && n(e, 'rx') == 0 && n(e, 'ry') == 0
                        ? [
                            ui.Offset(x, y),
                            ui.Offset(x + w, y),
                            ui.Offset(x + w, y + h),
                            ui.Offset(x, y + h),
                          ]
                        : null,
                    closed: true,
                  );
                }
                if (settled != null) painted = painted.expandToInclude(settled);
              }
              // A dashed ellipse has open dash endpoints: square caps can
              // extend beyond the ordinary closed-stroke radius. Enclose both
              // affine and settled scalar pens without altering the path.
              if (width > 0 &&
                  const {'circle', 'ellipse'}.contains(tag) &&
                  vectorEffect == 'none' &&
                  style['stroke-dasharray'] != null &&
                  style['stroke-dasharray'] != 'none') {
                final factor = style['stroke-linecap'] == 'square'
                    ? math.sqrt(2)
                    : 1.0;
                final settledRadius = svgSettledStrokeWidth(width, matrix) / 2;
                final supportX = math.max(dx, settledRadius) * factor;
                final supportY = math.max(dy, settledRadius) * factor;
                painted = painted.expandToInclude(
                  ui.Rect.fromLTRB(
                    geometry.left - supportX,
                    geometry.top - supportY,
                    geometry.right + supportX,
                    geometry.bottom + supportY,
                  ),
                );
              }
              if (width > 0 &&
                  lineBounds == null &&
                  rectBounds == null &&
                  strokeBounds == null &&
                  (!['rect', 'circle', 'ellipse'].contains(tag) ||
                      (tag == 'rect' &&
                          (matrix.entry(0, 1).abs() > 1e-10 ||
                              matrix.entry(1, 0).abs() > 1e-10)))) {
                warnings.add(
                  'Stroked $tag bounds require cap/join validation; viewport bounds retained.',
                );
              }
            }
            onBounds?.call(geometry, painted);
          }
        }
      }
      if (tag != 'use') {
        for (final child in e.childElements) {
          visit(
            child,
            matrix,
            seen,
            inherited: style,
            parentOpacity: opacity,
            inheritedClip: activeClip,
            parentViewport: childViewport,
          );
        }
      }
    }

    visit(root, Matrix4.identity(), {});
    return (paths, warnings.toList());
  }

  /// Unclipped geometric bounds in the target's own coordinate system.
  /// Referenced/text/image geometry is deliberately left unresolved here.
  static ui.Rect? _objectBounds(XmlElement element) {
    const shapes = {
      'g',
      'path',
      'rect',
      'circle',
      'ellipse',
      'polygon',
      'polyline',
      'line',
    };
    final copy = element.copy();
    if (!shapes.contains(copy.name.local) ||
        copy.descendants.whereType<XmlElement>().any(
          (e) => !shapes.contains(e.name.local),
        )) {
      return null;
    }
    copy.removeAttribute('transform');
    for (final node in [copy, ...copy.descendants.whereType<XmlElement>()]) {
      for (final name in ['clip-path', 'mask', 'filter']) {
        node.removeAttribute(name);
      }
      if (node.getAttribute('style') != null ||
          node.getAttribute('class') != null) {
        return null;
      }
    }
    ui.Rect? bounds;
    final parsed = parse(
      '<svg xmlns="http://www.w3.org/2000/svg">${copy.toXmlString()}</svg>',
      onBounds: (geometry, _) {
        bounds = bounds?.expandToInclude(geometry) ?? geometry;
      },
    );
    return parsed.$2.any((w) => w.contains('Percentage')) ? null : bounds;
  }

  /// Basic absolute and object-relative clips remain vector masks; metrics stay
  /// intact, so clipping does not invent cut edges or alter drawing duration.
  static ui.Path? _clipGeometry(
    XmlElement definition,
    Matrix4 target,
    Map<String, XmlElement> ids, {
    ui.Rect? objectBounds,
    ui.Size? viewport,
  }) {
    if (definition.name.local != 'clipPath') return null;
    final units = definition.getAttribute('clipPathUnits') ?? 'userSpaceOnUse';
    if (units != 'userSpaceOnUse' && units != 'objectBoundingBox') return null;
    if (units == 'objectBoundingBox' && objectBounds == null) return null;
    final expanded = definition.copy();
    // Resolve clip lengths in their own coordinate system before applying the
    // clip and target transforms. Object-bounding-box coordinates are unit size.
    final reference = units == 'objectBoundingBox'
        ? const ui.Size(1, 1)
        : viewport;
    bool resolveLengths(XmlElement element) {
      for (final key in [
        'x',
        'x1',
        'x2',
        'cx',
        'width',
        'rx',
        'y',
        'y1',
        'y2',
        'cy',
        'height',
        'ry',
        'r',
      ]) {
        final raw = element.getAttribute(key);
        if (raw == null) continue;
        final horizontal = ['x', 'x1', 'x2', 'cx', 'width', 'rx'].contains(key);
        final axis = reference == null
            ? null
            : key == 'r'
            ? math.sqrt(
                (reference.width * reference.width +
                        reference.height * reference.height) /
                    2,
              )
            : horizontal
            ? reference.width
            : reference.height;
        final value = _viewportLength(raw, axis);
        if (value == null) return false;
        element.setAttribute(key, value.toString());
      }
      return true;
    }

    for (final element in expanded.descendants.whereType<XmlElement>()) {
      if (!resolveLengths(element)) return null;
    }

    // SVG clip references must resolve directly to shapes. Do not recursively
    // expand arbitrary references: cycles and external resources stay warned.
    for (final use
        in expanded.descendants
            .whereType<XmlElement>()
            .where((e) => e.name.local == 'use')
            .toList()) {
      final href =
          use.getAttribute('href') ??
          use.getAttribute(
            'href',
            namespaceUri: 'http://www.w3.org/1999/xlink',
          );
      final source = href != null && href.startsWith('#')
          ? ids[href.substring(1)]
          : null;
      if (source == null ||
          !{
            'path',
            'rect',
            'circle',
            'ellipse',
            'polygon',
            'polyline',
            'line',
          }.contains(source.name.local)) {
        return null;
      }
      final shape = source.copy();
      if (!resolveLengths(shape)) return null;
      shape.removeAttribute('id');
      final translated = XmlElement(
        XmlName.parts('g'),
        [
          XmlAttribute(
            XmlName.parts('transform'),
            'translate(${n(use, 'x')} ${n(use, 'y')})',
          ),
        ],
        [shape],
      );
      final wrapper = XmlElement(
        XmlName.parts('g'),
        [
          for (final attr in use.attributes)
            if (!{
              'href',
              'x',
              'y',
              'width',
              'height',
              'id',
            }.contains(attr.name.local))
              attr.copy(),
        ],
        [translated],
      );
      // Percentage positions need viewport-aware length resolution.
      if ([
        'x',
        'y',
      ].any((key) => (use.getAttribute(key) ?? '').contains('%'))) {
        return null;
      }
      final parent = use.parent!;
      parent.children[parent.children.indexOf(use)] = wrapper;
    }
    final elements = expanded.descendants.whereType<XmlElement>();
    const supported = {
      'g',
      'path',
      'rect',
      'circle',
      'ellipse',
      'polygon',
      'polyline',
      'line',
    };
    if (elements.any(
      (e) =>
          !supported.contains(e.name.local) ||
          e.attributes.any(
            (a) =>
                [
                  'clip-path',
                  'mask',
                  'filter',
                  'style',
                  'class',
                ].contains(a.name.local) ||
                a.value.contains('%'),
          ),
    )) {
      return null;
    }
    // A clip is a geometric silhouette: paint, opacity and fill-rule do not
    // define it. Only clip-rule controls holes; visibility/display still apply.
    for (final element in elements) {
      for (final attr in element.attributes.toList()) {
        if (attr.name.local == 'opacity' ||
            attr.name.local.startsWith('stroke') ||
            attr.name.local.startsWith('fill')) {
          element.removeAttribute(attr.name.local);
        }
      }
    }
    final content = expanded.childElements.map((e) => e.toXmlString()).join();
    final rule = definition.getAttribute('clip-rule') ?? 'nonzero';
    final parsed = parse(
      '<svg xmlns="http://www.w3.org/2000/svg" fill-rule="$rule">${content.replaceAll('clip-rule=', 'fill-rule=')}</svg>',
    );
    if (parsed.$2.isNotEmpty) return null;
    final matrix = target.clone();
    if (units == 'objectBoundingBox') {
      if (objectBounds!.isEmpty) return ui.Path();
      matrix.translateByDouble(objectBounds.left, objectBounds.top, 0, 1);
      matrix.scaleByDouble(objectBounds.width, objectBounds.height, 1, 1);
    }
    matrix.multiply(_transform(definition.getAttribute('transform')));
    var result = ui.Path();
    for (final path in parsed.$1) {
      result = ui.Path.combine(
        ui.PathOperation.union,
        result,
        path.transform(matrix.storage),
      );
    }
    return result;
  }

  /// Viewport percentages use the enclosing viewport in its user coordinates.
  /// Font-relative lengths remain unresolved until font metrics are available.
  static double? _viewportLength(
    String? value,
    double? reference, {
    double? fallback,
  }) {
    if (value == null) return fallback;
    final match = RegExp(
      r'^([+-]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][+-]?\d+)?)(px|%)?$',
    ).firstMatch(value.trim());
    if (match == null) return null;
    final amount = double.tryParse(match[1]!);
    if (amount == null || !amount.isFinite) return null;
    return match[2] == '%'
        ? (reference == null ? null : amount * reference / 100)
        : amount;
  }

  static Matrix4 _viewport(XmlElement root, {double? width, double? height}) {
    final view = numbers(root.getAttribute('viewBox'));
    var rootMatrix = Matrix4.identity();
    if (view.length == 4 && view[2] > 0 && view[3] > 0) {
      final w = width ?? n(root, 'width', view[2]),
          h = height ?? n(root, 'height', view[3]);
      final sx = w / view[2], sy = h / view[3];
      final preserve =
          root.getAttribute('preserveAspectRatio') ?? 'xMidYMid meet';
      if (preserve == 'none') {
        rootMatrix.scaleByDouble(sx, sy, 1, 1);
        rootMatrix.translateByDouble(-view[0], -view[1], 0, 1);
      } else {
        final s = preserve.contains('slice')
            ? math.max(sx, sy)
            : math.min(sx, sy);
        final dx = preserve.contains('xMin')
            ? 0.0
            : preserve.contains('xMax')
            ? w - view[2] * s
            : (w - view[2] * s) / 2;
        final dy = preserve.contains('YMin')
            ? 0.0
            : preserve.contains('YMax')
            ? h - view[3] * s
            : (h - view[3] * s) / 2;
        rootMatrix.translateByDouble(dx, dy, 0, 1);
        rootMatrix.scaleByDouble(s, s, 1, 1);
        rootMatrix.translateByDouble(-view[0], -view[1], 0, 1);
      }
    }
    return rootMatrix;
  }

  static double numeric(String? value, double fallback) =>
      numbers(value).firstOrNull ?? fallback;

  static Matrix4 _transform(String? text) {
    final matrix = Matrix4.identity();
    for (final match in RegExp(r'(\w+)\s*\(([^)]*)\)').allMatches(text ?? '')) {
      final a = numbers(match[2]);
      final t = Matrix4.identity();
      switch (match[1]) {
        case 'matrix':
          if (a.length == 6) {
            t.setEntry(0, 0, a[0]);
            t.setEntry(1, 0, a[1]);
            t.setEntry(0, 1, a[2]);
            t.setEntry(1, 1, a[3]);
            t.setEntry(0, 3, a[4]);
            t.setEntry(1, 3, a[5]);
          }
        case 'translate':
          if (a.isNotEmpty) {
            t.translateByDouble(a[0], a.length > 1 ? a[1] : 0, 0, 1);
          }
        case 'scale':
          if (a.isNotEmpty) {
            t.scaleByDouble(a[0], a.length > 1 ? a[1] : a[0], 1, 1);
          }
        case 'rotate':
          if (a.isNotEmpty) {
            if (a.length > 2) t.translateByDouble(a[1], a[2], 0, 1);
            t.rotateZ(a[0] * math.pi / 180);
            if (a.length > 2) t.translateByDouble(-a[1], -a[2], 0, 1);
          }
        case 'skewX':
          if (a.isNotEmpty) t.setEntry(0, 1, math.tan(a[0] * math.pi / 180));
        case 'skewY':
          if (a.isNotEmpty) t.setEntry(1, 0, math.tan(a[0] * math.pi / 180));
      }
      matrix.multiply(t);
    }
    return matrix;
  }
}
