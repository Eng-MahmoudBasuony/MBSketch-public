import 'package:xml/xml.dart';

import 'dart:convert';

import 'dart:ui' show Rect;

import 'paint_writing.dart';

/// Animation geometry is separate from filled paper/colour regions. This
/// opt-in format leaves ordinary imported SVG and older projects unchanged.
const penTraceVersion = 'vtracer-pen-v1';
const faithfulPaintReveal = 'paint-sweep-v1';
const contourPaintReveal = 'contour-paint-v2';
const _penId = 'mbsketch-pen-geometry';

List<PaintWritingLine> localTraceWriting(String penSource) {
  try {
    final value = XmlDocument.parse(penSource).rootElement
        .getAttribute(paintWritingAttribute);
    if (value == null || value.length > maximumPaintWritingEncodedLength) {
      return const [];
    }
    return readPaintWriting(jsonDecode(value));
  } catch (_) {
    return const [];
  }
}

/// Explicit, reversible animation-only upgrade. Preserve all paint/pen nodes.
String withLocalTraceWriting(String source, List<PaintWritingLine> writing) {
  if (writing.isEmpty || localTracePenSource(source) == null) return source;
  if (writing.length > maxPaintWritingLines ||
      writing.any((line) => line.spans.length > maxPaintWritingSpans)) {
    throw const FormatException('Writing geometry exceeds limits');
  }
  final validated = readPaintWriting(paintWritingJson(writing));
  if (validated.length != writing.length) {
    throw const FormatException('Invalid source writing geometry');
  }
  final document = XmlDocument.parse(source);
  if (document.rootElement.getAttribute('data-mbsketch-reveal') !=
      contourPaintReveal) {
    return source;
  }
  document.rootElement.setAttribute(
    paintWritingAttribute,
    jsonEncode(paintWritingJson(writing)),
  );
  return document.toXmlString();
}

bool supportsLocalTraceRepair(String source, int width, int height) {
  try {
    final root = XmlDocument.parse(source).rootElement;
    return root.getAttribute('data-mbsketch-trace') == penTraceVersion &&
        root.getAttribute('data-mbsketch-reveal') == contourPaintReveal &&
        root.getAttribute('data-mbsketch-color-trace') == 'pixel-boundary-v1' &&
        int.tryParse(root.getAttribute('width') ?? '') == width &&
        int.tryParse(root.getAttribute('height') ?? '') == height &&
        localTracePenSource(source) != null;
  } catch (_) {
    return false;
  }
}

/// Append a transparent repair without retracing approved paint or pen paths.
/// Both traces use the same pixel coordinate system; other SVG formats must
/// retain their original artwork rather than be flattened by this operation.
String appendLocalTraceRepair(
  String original,
  String addition, {
  Rect? replaceRegion,
}) {
  final source = XmlDocument.parse(original);
  final patch = XmlDocument.parse(addition);
  final root = source.rootElement, added = patch.rootElement;
  for (final trace in [root, added]) {
    if (trace.getAttribute('data-mbsketch-trace') != penTraceVersion ||
        trace.getAttribute('data-mbsketch-reveal') != contourPaintReveal ||
        trace.getAttribute('data-mbsketch-color-trace') !=
            'pixel-boundary-v1' ||
        trace.childElements.any(
          (e) => !{'path', 'defs', 'g'}.contains(e.name.local),
        )) {
      throw const FormatException('Unsupported repair trace');
    }
  }
  if (root.getAttribute('width') != added.getAttribute('width') ||
      root.getAttribute('height') != added.getAttribute('height')) {
    throw const FormatException('Repair trace dimensions changed');
  }
  XmlElement pen(XmlElement trace) => trace
      .findAllElements('g')
      .singleWhere((e) => e.getAttribute('id') == _penId);
  final sourcePen = pen(root), addedPen = pen(added);
  final newPaint = added.childElements
      .where((e) => e.name.local == 'path')
      .map((e) => e.copy())
      .toList();
  if (replaceRegion == null) {
    root.children.insertAll(root.children.indexOf(sourcePen.parent!), newPaint);
  } else {
    if ([
          replaceRegion.left,
          replaceRegion.top,
          replaceRegion.right,
          replaceRegion.bottom,
        ].any((v) => !v.isFinite || v < 0 || v > 1) ||
        replaceRegion.isEmpty) {
      throw const FormatException('Invalid repair region');
    }
    final width = int.parse(root.getAttribute('width')!),
        height = int.parse(root.getAttribute('height')!);
    int edge(double v, int dimension) =>
        (v * dimension - .5).ceil().clamp(0, dimension);
    final left = edge(replaceRegion.left, width),
        right = edge(replaceRegion.right, width);
    final top = edge(replaceRegion.top, height),
        bottom = edge(replaceRegion.bottom, height);
    final mask = 'M$left $top H$right V$bottom H$left Z';
    final usedIds = root.descendants
        .whereType<XmlElement>()
        .map((e) => e.getAttribute('id'))
        .toSet();
    var serial = 0;
    while (usedIds.contains('mbsketch-repair-$serial') ||
        usedIds.contains('mbsketch-repair-$serial-inside')) {
      serial++;
    }
    final outsideId = 'mbsketch-repair-$serial', insideId = '$outsideId-inside';
    final defs = sourcePen.parent as XmlElement;
    void clip(String id, String path) => defs.children.add(
      XmlElement(
        XmlName.parts('clipPath'),
        [XmlAttribute(XmlName.parts('id'), id)],
        [
          XmlElement(XmlName.parts('path'), [
            XmlAttribute(XmlName.parts('d'), path),
            XmlAttribute(XmlName.parts('clip-rule'), 'evenodd'),
            XmlAttribute(XmlName.parts('fill-rule'), 'evenodd'),
          ]),
        ],
      ),
    );
    clip(outsideId, 'M0 0 H$width V$height H0 Z $mask');
    clip(insideId, mask);
    final oldPaint = root.childElements
        .where((e) => e.name.local != 'defs')
        .toList();
    root.children.removeWhere(oldPaint.contains);
    root.children.insertAll(0, [
      XmlElement(XmlName.parts('g'), [
        XmlAttribute(XmlName.parts('clip-path'), 'url(#$outsideId)'),
      ], oldPaint),
      XmlElement(XmlName.parts('g'), [
        XmlAttribute(XmlName.parts('clip-path'), 'url(#$insideId)'),
      ], newPaint),
    ]);
  }
  sourcePen.children.addAll(addedPen.childElements.map((e) => e.copy()));
  return source.toXmlString();
}

String? localTracePenSource(String source) {
  if (!source.contains(penTraceVersion)) return null;
  final doc = XmlDocument.parse(source);
  if (doc.rootElement.getAttribute('data-mbsketch-trace') != penTraceVersion) {
    return null;
  }
  final groups = doc
      .findAllElements('g')
      .where((e) => e.getAttribute('id') == _penId);
  if (groups.length != 1) return null;
  final paths = groups.single.childElements;
  if (paths.isEmpty || paths.any((p) => p.name.local != 'path')) return null;
  return XmlElement(
    doc.rootElement.name,
    doc.rootElement.attributes.map((a) => a.copy()),
    paths.map((p) => p.copy()),
  ).toXmlString();
}

/// Native tracer emits absolute M/C/L/Z paths. Keep control-point bounds
/// conservative, so pruning never cuts a retained contour or reshapes a glyph.
String combineLocalTrace(Map<String, String> sources) {
  final color = XmlDocument.parse(sources['color']!);
  final pen = XmlDocument.parse(sources['pen']!);
  final root = color.rootElement;
  final paths = root.childElements.toList();
  if (root.name.local != 'svg' || paths.any((p) => p.name.local != 'path')) {
    throw const FormatException('Expected flat vector trace');
  }
  final simplify =
      paths.length > 1000 &&
      root.getAttribute('data-mbsketch-color-trace') != 'pixel-boundary-v1';
  final numbers = RegExp(r'[-+]?(?:\d*\.\d+|\d+\.?\d*)(?:[eE][-+]?\d+)?');
  final remove = <XmlNode>{};
  for (final path in paths) {
    final data = path.getAttribute('d') ?? '';
    if (data.trim().isEmpty) {
      remove.add(path);
      continue;
    }
    if (!simplify ||
        RegExp(r'[A-Za-z]')
            .allMatches(data)
            .any((m) => !{'M', 'C', 'L', 'Z', 'e', 'E'}.contains(m[0]))) {
      continue;
    }
    final values = numbers
        .allMatches(data)
        .map((m) => double.parse(m[0]!))
        .toList();
    if (values.length < 4 || values.length.isOdd) continue;
    var left = values[0], right = left, top = values[1], bottom = top;
    for (var i = 2; i < values.length; i += 2) {
      final x = values[i], y = values[i + 1];
      if (x < left) left = x;
      if (x > right) right = x;
      if (y < top) top = y;
      if (y > bottom) bottom = y;
    }
    if ((right - left) * (bottom - top) < 8) remove.add(path);
  }
  root.children.removeWhere(remove.contains);
  final ink = pen.rootElement.childElements
      .where(
        (p) =>
            p.name.local == 'path' &&
            (p.getAttribute('d') ?? '').trim().isNotEmpty,
      )
      .toList();
  // A uniformly pale image can have no ink; its boundary still supplies a
  // real pen contour rather than an invisible or synthetic raster wipe.
  final animation = ink.isEmpty ? root.childElements.take(1) : ink;
  root.children.add(
    XmlElement(XmlName.parts('defs'), [], [
      XmlElement(XmlName.parts('g'), [
        XmlAttribute(XmlName.parts('id'), _penId),
      ], animation.map((p) => p.copy())),
    ]),
  );
  root.setAttribute('data-mbsketch-trace', penTraceVersion);
  root.setAttribute(
    'data-mbsketch-reveal',
    sources['reveal'] ?? faithfulPaintReveal,
  );
  if (sources['writing'] case final String writing) {
    if (writing.length > maximumPaintWritingEncodedLength) {
      throw const FormatException('Writing geometry exceeds limits');
    }
    final validated = readPaintWriting(jsonDecode(writing));
    if (validated.isNotEmpty) {
      root.setAttribute(
        paintWritingAttribute,
        jsonEncode(paintWritingJson(validated)),
      );
    }
  }
  return color.toXmlString();
}
