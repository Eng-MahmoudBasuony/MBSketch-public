part of 'svg_contours.dart';

void _reportContourBounds({
  required XmlElement e,
  required String tag,
  required ui.Path p,
  required ui.Path world,
  required Matrix4 matrix,
  required Map<String, String> style,
  required Set<String> warnings,
  required void Function(ui.Rect, ui.Rect)? onBounds,
}) {
  var geometry = tag == 'path'
      ? svgPathBounds(e.getAttribute('d') ?? '', matrix)
      : world.getBounds();
  if (tag == 'ellipse' || tag == 'circle') {
    final rx = SvgContours.n(e, 'rx', SvgContours.n(e, 'r')),
        ry = SvgContours.n(e, 'ry', SvgContours.n(e, 'r')),
        cx = SvgContours.n(e, 'cx'),
        cy = SvgContours.n(e, 'cy');
    final centre = ui.Offset(
      matrix.entry(0, 0) * cx + matrix.entry(0, 1) * cy + matrix.entry(0, 3),
      matrix.entry(1, 0) * cx + matrix.entry(1, 1) * cy + matrix.entry(1, 3),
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
      final width = SvgContours.numeric(style['stroke-width'], 1);
      final dx =
          width /
          2 *
          math.sqrt(
            math.pow(matrix.entry(0, 0), 2) + math.pow(matrix.entry(0, 1), 2),
          );
      final dy =
          width /
          2 *
          math.sqrt(
            math.pow(matrix.entry(1, 0), 2) + math.pow(matrix.entry(1, 1), 2),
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
              ui.Offset(SvgContours.n(e, 'x1'), SvgContours.n(e, 'y1')),
              ui.Offset(SvgContours.n(e, 'x2'), SvgContours.n(e, 'y2')),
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
          ui.Offset(SvgContours.n(e, 'x1'), SvgContours.n(e, 'y1')),
          ui.Offset(SvgContours.n(e, 'x2'), SvgContours.n(e, 'y2')),
          width,
          style['stroke-linecap'] ?? 'butt',
          matrix,
          SvgContours.numbers(dash),
          double.parse(dashOffset),
        );
      }
      final rectBounds =
          tag == 'rect' &&
              SvgContours.n(e, 'rx') == 0 &&
              SvgContours.n(e, 'ry') == 0 &&
              SvgContours.n(e, 'width') > 0 &&
              SvgContours.n(e, 'height') > 0 &&
              width > 0 &&
              (style['stroke-linejoin'] ?? 'miter') == 'miter' &&
              SvgContours.numeric(style['stroke-miterlimit'], 4) >=
                  math.sqrt(2) &&
              (style['stroke-dasharray'] == null ||
                  style['stroke-dasharray'] == 'none') &&
              (style['vector-effect'] == null ||
                  style['vector-effect'] == 'none')
          ? svgMiterRectBounds(
              ui.Rect.fromLTWH(
                SvgContours.n(e, 'x'),
                SvgContours.n(e, 'y'),
                SvgContours.n(e, 'width'),
                SvgContours.n(e, 'height'),
              ),
              width,
              matrix,
            )
          : null;
      List<ui.Offset>? points;
      if (tag == 'polygon' || tag == 'polyline') {
        final values = SvgContours.numbers(e.getAttribute('points'));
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
              miterLimit: SvgContours.numeric(style['stroke-miterlimit'], 4),
              pathData: tag == 'path' ? e.getAttribute('d') ?? '' : null,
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
          miterLimit: SvgContours.numeric(style['stroke-miterlimit'], 4),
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
          SvgContours.numbers(dash),
          double.parse(dashOffset),
          matrix,
          width,
          style['stroke-linecap'] ?? 'butt',
          style['stroke-linejoin'] ?? 'miter',
          SvgContours.numeric(style['stroke-miterlimit'], 4),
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
            worldPoint(SvgContours.n(e, 'x1'), SvgContours.n(e, 'y1')),
            worldPoint(SvgContours.n(e, 'x2'), SvgContours.n(e, 'y2')),
            settledWidth,
            style['stroke-linecap'] ?? 'butt',
            Matrix4.identity(),
          );
        } else {
          final x = SvgContours.n(e, 'x'), y = SvgContours.n(e, 'y');
          final w = SvgContours.n(e, 'width'), h = SvgContours.n(e, 'height');
          settled = svgStrokeBounds(
            path: p,
            transform: matrix,
            width: settledWidth,
            cap: style['stroke-linecap'] ?? 'butt',
            join: style['stroke-linejoin'] ?? 'miter',
            miterLimit: SvgContours.numeric(style['stroke-miterlimit'], 4),
            nonScaling: true,
            polyline:
                tag == 'rect' &&
                    SvgContours.n(e, 'rx') == 0 &&
                    SvgContours.n(e, 'ry') == 0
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
        final factor = style['stroke-linecap'] == 'square' ? math.sqrt(2) : 1.0;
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
