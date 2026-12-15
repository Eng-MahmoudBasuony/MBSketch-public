part of 'svg_contours.dart';

/// Unclipped geometric bounds in the target's own coordinate system.
/// Referenced/text/image geometry is deliberately left unresolved here.
ui.Rect? _objectBounds(XmlElement element) {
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
  final parsed = SvgContours.parse(
    '<svg xmlns="http://www.w3.org/2000/svg">${copy.toXmlString()}</svg>',
    onBounds: (geometry, _) {
      bounds = bounds?.expandToInclude(geometry) ?? geometry;
    },
  );
  return parsed.$2.any((w) => w.contains('Percentage')) ? null : bounds;
}

/// Basic absolute and object-relative clips remain vector masks; metrics stay
/// intact, so clipping does not invent cut edges or alter drawing duration.
ui.Path? _clipGeometry(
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
        use.getAttribute('href', namespaceUri: 'http://www.w3.org/1999/xlink');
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
          'translate(${SvgContours.n(use, 'x')} ${SvgContours.n(use, 'y')})',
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
    if (['x', 'y'].any((key) => (use.getAttribute(key) ?? '').contains('%'))) {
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
  final parsed = SvgContours.parse(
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
