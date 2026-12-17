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

part 'svg_coordinates.dart';
part 'svg_contour_bounds.dart';
part 'svg_clip_geometry.dart';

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
    void Function(int count, String? color, double width)? onOutline,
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
          onOutline: onOutline,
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
          onOutline?.call(
            metrics.length,
            style['stroke'],
            (double.tryParse(style['stroke-width'] ?? '1') ?? 0) *
                math.sqrt(
                  matrix.entry(0, 0) * matrix.entry(0, 0) +
                      matrix.entry(1, 0) * matrix.entry(1, 0),
                ),
          );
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
          _reportContourBounds(
            e: e,
            tag: tag,
            p: p,
            world: world,
            matrix: matrix,
            style: style,
            warnings: warnings,
            onBounds: onBounds,
          );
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

  static double numeric(String? value, double fallback) =>
      numbers(value).firstOrNull ?? fallback;
}
