import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_graphics_compiler/vector_graphics_compiler.dart' as vg;
import 'package:xml/xml.dart';

import 'svg_style.dart';
import 'svg_primitive_path.dart';
import 'svg_outline_flattening.dart';

/// Settled WPF pen compatibility for bounded straight, curved and dashed strokes.
/// Original SVG/animation geometry is retained by the caller. Unsupported SVG
/// features stay on the existing renderer; this is deliberately not a full
/// stroke-to-outline implementation.
String resolveWpfStraightJoins(String source) {
  final doc = XmlDocument.parse(source);
  final elements = doc.descendants.whereType<XmlElement>().toList();
  // Avoid changing CSS paint, references or effects. Finite nonsingular matrices transform the outline
  // itself, preserving the full affine pen rather than a scalar stroke width.
  for (final e in elements) {
    if (['style', 'use', 'mask', 'filter', 'marker'].contains(e.name.local) ||
        e.getAttribute('style') != null ||
        e.getAttribute('class') != null ||
        e.getAttribute('vector-effect') != null ||
        e.getAttribute('filter') != null ||
        e.getAttribute('mask') != null) {
      return source;
    }
    final transform = e.getAttribute('transform');
    if (transform != null && !_supportedTransform(transform)) return source;
  }
  final styles = SvgStyles(doc, <String>{});
  final resolved = <XmlElement, Map<String, String>>{};
  for (final e in elements) {
    resolved[e] = styles.resolve(
      e,
      e.parent is XmlElement ? resolved[e.parent] ?? const {} : const {},
    );
  }
  var changed = false;
  for (final e in elements.where(
    (e) => ['path', 'line', 'rect', 'circle', 'ellipse'].contains(e.name.local),
  )) {
    final style = resolved[e]!;
    final stroke = style['stroke'];
    final width = double.tryParse(style['stroke-width'] ?? '1');
    final join = style['stroke-linejoin'] ?? 'miter';
    final cap = style['stroke-linecap'] ?? 'butt';
    final explicitLimit = e.getAttribute('stroke-miterlimit');
    final limit = double.tryParse(style['stroke-miterlimit'] ?? '');
    // SharpVectors checks the local attribute before resolving inheritance.
    // Without it, a local round cap requests 1; otherwise WPF Pen defaults to 10.
    final effectiveLimit = explicitLimit == null || explicitLimit.trim().isEmpty
        ? (e.getAttribute('stroke-linecap') == 'round' ? 1.0 : 10.0)
        : (limit != null && width != null && limit / width >= 1.8
              ? limit
              : 1.0);
    // SharpVectors 1.8.5 uses a unit miter when explicit limit/width < 1.8.
    // Larger explicit values keep their limit. Repeated vertices force a unit join.

    if (stroke == null ||
        stroke == 'none' ||
        stroke.contains('url(') ||
        width == null ||
        !width.isFinite ||
        width <= 0 ||
        style['fill'] != 'none' ||
        !['butt', 'square', 'round'].contains(cap) ||
        [e, ...e.ancestors.whereType<XmlElement>()].any(
          (node) => node.attributes.any(
            (a) =>
                (node != e && a.name.local.startsWith('stroke-dash')) ||
                a.name.local.startsWith('marker') ||
                ['clip-path', 'mask', 'filter'].contains(a.name.local),
          ),
        ) ||
        (join != 'bevel' &&
            join != 'round' &&
            !(join == 'miter' &&
                (explicitLimit == null ||
                    (limit != null && limit.isFinite && limit >= 1))))) {
      continue;
    }
    if (e.name.local == 'circle' || e.name.local == 'ellipse') {
      if (e.getAttribute('stroke-dasharray') != null) continue;
      var combined = vg.AffineMatrix.identity;
      for (final node in [
        ...e.ancestors.whereType<XmlElement>().toList().reversed,
        e,
      ]) {
        final raw = node.getAttribute('transform');
        if (raw != null) {
          combined = combined.multiplied(_validatedTransform(raw)!);
        }
      }
      final sx = combined.a * combined.a + combined.b * combined.b;
      final sy = combined.c * combined.c + combined.d * combined.d;
      final dot = combined.a * combined.c + combined.b * combined.d;
      if ((sx - sy).abs() <= 1e-10 && dot.abs() <= 1e-10) continue;

      double value(String key, [double fallback = 0]) =>
          e.getAttribute(key) == null
          ? fallback
          : double.tryParse(e.getAttribute(key)!) ?? double.nan;
      final outline = svgEllipseStrokeOutline(
        value('cx'),
        value('cy'),
        value('rx', value('r')),
        value('ry', value('r')),
        width,
      );
      if (outline == null) continue;
      final target = XmlElement(
        XmlName.parts('path', prefix: e.name.prefix),
        e.attributes.map((a) => a.copy()).toList(),
      );
      target.setAttribute('d', outline);
      target.setAttribute('fill', stroke);
      target.setAttribute('fill-rule', 'nonzero');
      target.setAttribute('stroke', 'none');
      target.setAttribute('fill-opacity', style['stroke-opacity'] ?? '1');
      e.replace(target);
      changed = true;
      continue;
    }
    String? data = e.getAttribute('d');
    double? coordinate(String key, [double fallback = 0]) =>
        e.getAttribute(key) == null
        ? fallback
        : double.tryParse(e.getAttribute(key)!);
    if (e.name.local == 'line') {
      final coords = ['x1', 'y1', 'x2', 'y2'].map(coordinate).toList();
      if (coords.any((v) => v == null || !v.isFinite)) continue;
      data = 'M${coords[0]} ${coords[1]}L${coords[2]} ${coords[3]}';
    } else if (e.name.local == 'rect') {
      final x = coordinate('x'),
          y = coordinate('y'),
          w = coordinate('width'),
          h = coordinate('height');
      if ([x, y, w, h].any((v) => v == null || !v.isFinite) ||
          w! <= 0 ||
          h! <= 0 ||
          coordinate('rx') != 0 ||
          coordinate('ry') != 0) {
        continue;
      }
      data = 'M$x $y L${x! + w} $y L${x + w} ${y! + h} L$x ${y + h}Z';
    }
    data ??= '';
    final affinePen = [e, ...e.ancestors.whereType<XmlElement>()].any((node) {
      final transform = node.getAttribute('transform');
      return transform != null && !_translationOnly(transform);
    });
    final curved = RegExp('[CcSsQqTtAa]').hasMatch(data);
    final dashText = e.getAttribute('stroke-dasharray');
    final dashed = dashText != null && dashText != 'none';
    final requestedOffset = double.tryParse(
      e.getAttribute('stroke-dashoffset') ?? '0',
    );
    if ((curved || dashed) &&
        !affinePen &&
        (!dashed ||
            requestedOffset == null ||
            requestedOffset == 0 ||
            width == 1)) {
      continue;
    }
    var parsed = vg.parseSvgPathData(data);
    if (dashed) {
      if (!RegExp(r'^[0-9eE+.,\s-]+$').hasMatch(dashText)) continue;
      final pattern = dashText
          .trim()
          .split(RegExp(r'[\s,]+'))
          .map(double.tryParse)
          .toList();
      final offset = double.tryParse(
        e.getAttribute('stroke-dashoffset') ?? '0',
      );
      if (pattern.isEmpty ||
          pattern.any((v) => v == null || !v.isFinite || v <= 0) ||
          offset == null ||
          !offset.isFinite) {
        continue;
      }
      final values = pattern.cast<double>();
      final bounds = parsed.bounds();
      if ((bounds.width + bounds.height) / values.reduce(math.min) > 1000) {
        continue;
      }
      // SharpVectors 1.8.5 divides dash lengths by pen width but passes
      // the offset directly to WPF, whose offset is itself in pen-width units.
      final scaledOffset = offset * width;
      if (!scaledOffset.isFinite) continue;
      parsed = parsed.dashed(values, offset: scaledOffset);
    }
    final rawCommands = parsed.commands.toList();
    var combined = vg.AffineMatrix.identity;
    for (final node in [
      ...e.ancestors.whereType<XmlElement>().toList().reversed,
      e,
    ]) {
      final transform = node.getAttribute('transform');
      if (transform != null) {
        combined = combined.multiplied(_validatedTransform(transform)!);
      }
    }
    final scale = math.sqrt(
      combined.a * combined.a +
          combined.b * combined.b +
          combined.c * combined.c +
          combined.d * combined.d,
    );
    final commands = curved
        ? flattenOutlineCommands(
            rawCommands,
            tolerance: .005 / math.max(1, scale),
          )
        : rawCommands;
    if (commands == null) continue;
    final contours = <({List<Offset> points, bool closed})>[];
    var points = <Offset>[];
    var valid = true;
    var closed = false;
    for (final c in commands) {
      if (c is vg.MoveToCommand) {
        if (points.isNotEmpty) contours.add((points: points, closed: closed));
        points = [Offset(c.x, c.y)];
        closed = false;
      } else if (!closed && c is vg.LineToCommand && points.isNotEmpty) {
        points.add(Offset(c.x, c.y));
      } else if (!closed && c is vg.CloseCommand && points.isNotEmpty) {
        closed = true;
      } else {
        valid = false;
        break;
      }
    }
    if (points.isNotEmpty) contours.add((points: points, closed: closed));
    // The dash compiler emits a move-only initial contour when starting in a
    // gap. It has no paint for these strictly positive dash patterns.
    if (dashed) contours.removeWhere((c) => c.points.length == 1);
    // Convert atomically: a degenerate or unsupported subpath keeps the entire
    // original path, including its opacity and existing renderer behavior.
    if (!valid ||
        contours.isEmpty ||
        contours.any(
          (c) =>
              c.points.length < (e.name.local == 'line' || dashed ? 2 : 3) ||
              c.points.any((p) => !p.dx.isFinite || !p.dy.isFinite),
        )) {
      continue;
    }
    // Preserve the existing rasterizer when neither pen clips any corner.
    // This also avoids new antialiasing differences for ordinary default joins.
    final rawLimit = limit ?? 4.0;
    if (!dashed &&
        explicitLimit == null &&
        join == 'miter' &&
        !affinePen &&
        contours.every((c) {
          if (c.closed) return false;
          for (var i = 1; i < c.points.length - 1; i++) {
            final a = c.points[i] - c.points[i - 1],
                b = c.points[i + 1] - c.points[i];
            if (a.distance == 0 || b.distance == 0) return false;
            final dot = (a.dx * b.dx + a.dy * b.dy) / (a.distance * b.distance);
            final cosine = math.sqrt(math.max(0, (1 + dot) / 2));
            if (cosine == 0 ||
                1 / cosine > math.min(rawLimit, effectiveLimit)) {
              return false;
            }
          }
          return true;
        })) {
      continue;
    }
    if (!dashed &&
        join == 'bevel' &&
        !affinePen &&
        cap != 'round' &&
        contours.every(
          (c) =>
              !c.closed &&
              !List.generate(
                c.points.length - 1,
                (i) => c.points[i] == c.points[i + 1],
              ).any((same) => same),
        )) {
      continue;
    }
    final outlines = <String>[];
    for (final contour in contours) {
      final outline = wpfStraightStrokeOutline(
        contour.points,
        width,
        bevel: join == 'bevel',
        roundJoins: join == 'round',
        closed: contour.closed,
        miterLimit: effectiveLimit,
        squareCaps: cap == 'square',
        roundCaps: cap == 'round',
      );
      if (outline == null) break;
      outlines.add(outline);
    }
    if (outlines.length != contours.length) continue;
    // One positive-winding fill keeps overlapping strokes at one opacity.
    final outline = outlines.toSet().join();
    final target = e.name.local == 'path'
        ? e
        : XmlElement(
            XmlName.parts('path', prefix: e.name.prefix),
            e.attributes.map((a) => a.copy()).toList(),
          );
    if (target != e) e.replace(target);
    target.setAttribute('d', outline);
    target.setAttribute('fill', stroke);
    target.setAttribute('fill-rule', 'nonzero');
    target.setAttribute('stroke', 'none');
    // Stroke opacity becomes fill opacity; element/group opacity stays intact.
    target.setAttribute('fill-opacity', style['stroke-opacity'] ?? '1');
    changed = true;
  }
  return changed ? doc.toXmlString() : source;
}

vg.AffineMatrix? _validatedTransform(String text) {
  final pattern = RegExp(
    r'(matrix|translate|scale|rotate|skewX|skewY)\s*\(([^()]*)\)',
  );
  var cursor = 0;
  for (final match in pattern.allMatches(text)) {
    if (!RegExp(r'^[\s,]*$').hasMatch(text.substring(cursor, match.start))) {
      return null;
    }
    final raw = match[2]!.trim();
    final args = raw.split(RegExp(r'[\s,]+')).map(double.tryParse).toList();
    if (args.any((a) => a == null || !a.isFinite)) return null;
    final validCount = switch (match[1]) {
      'matrix' => args.length == 6,
      'translate' || 'scale' => args.length == 1 || args.length == 2,
      'rotate' => args.length == 1 || args.length == 3,
      _ => args.length == 1,
    };
    if (!validCount) return null;
    if (match[1]!.startsWith('skew') &&
        math.cos(args.first! * math.pi / 180).abs() < 1e-12) {
      return null;
    }
    cursor = match.end;
  }
  if (cursor == 0 || !RegExp(r'^[\s,]*$').hasMatch(text.substring(cursor))) {
    return null;
  }
  try {
    final m = vg.parseTransform(text);
    if (m == null || [m.a, m.b, m.c, m.d, m.e, m.f].any((n) => !n.isFinite)) {
      return null;
    }
    final det = m.a * m.d - m.b * m.c;
    return det.isFinite && det.abs() > 1e-12 ? m : null;
  } on Object {
    return null;
  }
}

bool _supportedTransform(String text) => _validatedTransform(text) != null;

bool _translationOnly(String text) {
  final m = _validatedTransform(text);
  return m != null && m.a == 1 && m.b == 0 && m.c == 0 && m.d == 1;
}

/// Positive-winding polygons form one filled union, avoiding opacity seams.
/// A skipped zero-length edge forces a radius-limited miter (WPF DoCorner).
String? wpfStraightStrokeOutline(
  List<Offset> source,
  double width, {
  required bool bevel,
  double miterLimit = 1,
  bool closed = false,
  bool roundJoins = false,
  bool squareCaps = false,
  bool roundCaps = false,
}) {
  final points = <Offset>[];
  final repeated = <bool>[];
  for (final p in source) {
    if (points.isNotEmpty && points.last == p) {
      repeated[repeated.length - 1] = true;
    } else {
      points.add(p);
      repeated.add(false);
    }
  }
  if (closed && points.length > 1 && points.first == points.last) {
    repeated[0] = repeated[0] || repeated.last;
    points.removeLast();
    repeated.removeLast();
  }
  if (points.length < (closed ? 3 : 2)) return null;
  final r = width / 2;
  final directions = <Offset>[];
  for (var i = 0; i < points.length - (closed ? 0 : 1); i++) {
    final d = points[(i + 1) % points.length] - points[i];
    if (d.distance < 1e-8) return null;
    directions.add(d / d.distance);
  }
  final out = StringBuffer();
  void polygon(List<Offset> p) {
    var area = 0.0;
    for (var i = 0; i < p.length; i++) {
      final a = p[i], b = p[(i + 1) % p.length];
      area += a.dx * b.dy - a.dy * b.dx;
    }
    if (area < 0) p = p.reversed.toList();
    out.write('M${p.first.dx} ${p.first.dy}');
    for (final v in p.skip(1)) {
      out.write('L${v.dx} ${v.dy}');
    }
    out.write('Z');
  }

  for (var i = 0; i < directions.length; i++) {
    final d = directions[i];
    final a =
        points[i] - (!closed && squareCaps && i == 0 ? d * r : Offset.zero);
    final b =
        points[(i + 1) % points.length] +
        (!closed && squareCaps && i == directions.length - 1
            ? d * r
            : Offset.zero);
    final n = Offset(-d.dy, d.dx) * r;
    polygon([a + n, b + n, b - n, a - n]);
  }
  for (var i = closed ? 0 : 1; i < points.length - (closed ? 0 : 1); i++) {
    final a = directions[(i - 1 + directions.length) % directions.length],
        b = directions[i];
    final cross = a.dx * b.dy - a.dy * b.dx;
    final dot = a.dx * b.dx + a.dy * b.dy;
    // U-turns need WPF's separate 180-degree treatment. Keep existing fallback.
    if (dot < -0.999999) return null;
    if (cross.abs() < 1e-10) continue;
    final side = cross > 0 ? -1.0 : 1.0;
    final n1 = Offset(-a.dy, a.dx) * (side * r);
    final n2 = Offset(-b.dy, b.dx) * (side * r);
    final c = points[i];
    if (roundJoins && !repeated[i]) {
      final first = cross > 0 ? n1 : n2;
      final last = cross > 0 ? n2 : n1;
      var angle = math.atan2(first.dy, first.dx);
      var sweep = math.atan2(last.dy, last.dx) - angle;
      if (sweep < 0) sweep += 2 * math.pi;
      final count = (sweep / (math.pi / 2)).ceil().clamp(1, 2);
      final step = sweep / count;
      out.write('M${c.dx} ${c.dy}L${c.dx + first.dx} ${c.dy + first.dy}');
      for (var j = 0; j < count; j++) {
        final next = angle + step, k = 4 / 3 * math.tan(step / 4);
        final from = c + Offset(math.cos(angle), math.sin(angle)) * r;
        final to = c + Offset(math.cos(next), math.sin(next)) * r;
        final cp1 = from + Offset(-math.sin(angle), math.cos(angle)) * (r * k);
        final cp2 = to - Offset(-math.sin(next), math.cos(next)) * (r * k);
        out.write('C${cp1.dx} ${cp1.dy} ${cp2.dx} ${cp2.dy} ${to.dx} ${to.dy}');
        angle = next;
      }
      out.write('Z');
    } else if (bevel && !repeated[i]) {
      polygon([c, c + n1, c + n2]);
    } else {
      final sum = n1 + n2;
      final bisector = sum / sum.distance;
      final apex = sum / (1 + dot);
      final startProjection = n1.dx * bisector.dx + n1.dy * bisector.dy;
      final apexProjection = apex.distance;
      final t =
          ((r * (repeated[i] ? 1 : miterLimit) - startProjection) /
                  math.max(1e-15, apexProjection - startProjection))
              .clamp(0.0, 1.0);
      polygon([
        c,
        c + n1,
        c + n1 + (apex - n1) * t,
        c + n2 + (apex - n2) * t,
        c + n2,
      ]);
    }
  }
  if (roundCaps && !closed) {
    // WPF DoRoundCap uses two quarter Beziers aligned to the segment tangent,
    // not an axis-aligned SVG circle (their extrema differ slightly).
    const k = 0.5522847498307933984;
    for (final (p, direction) in [
      (points.first, -directions.first),
      (points.last, directions.last),
    ]) {
      final along = direction * r;
      final across = Offset(-direction.dy, direction.dx) * r;
      final start = p - across, end = p + across, mid = p + along;
      final c1 = start + along * k, c2 = mid - across * k;
      final c3 = mid + across * k, c4 = end + along * k;
      out.write(
        'M${start.dx} ${start.dy}'
        'C${c1.dx} ${c1.dy} ${c2.dx} ${c2.dy} ${mid.dx} ${mid.dy}'
        'C${c3.dx} ${c3.dy} ${c4.dx} ${c4.dy} ${end.dx} ${end.dy}Z',
      );
    }
  }
  return out.toString();
}
