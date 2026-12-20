part of 'graphic_connections.dart';

Graphic _connectionInk(
  Graphic graphic,
  Map link,
  List<Offset> points,
  num strokeWidth,
) {
  final reveal = link[boardArrowKey] == true
      ? ' data-mbsketch-reveal="centerline"'
      : '';
  final tip = points.last, before = points[points.length - 2];
  final direction = (tip - before) / (tip - before).distance;
  final normal = Offset(-direction.dy, direction.dx);
  final wings = [
    tip -
        direction * strokeWidth.toDouble() * clearanceHeadLengthInStrokes +
        normal * strokeWidth.toDouble() * clearanceHeadHalfWidthInStrokes,
    tip -
        direction * strokeWidth.toDouble() * clearanceHeadLengthInStrokes -
        normal * strokeWidth.toDouble() * clearanceHeadHalfWidthInStrokes,
  ];
  final allPoints = [...points, if (link['arrow'] == true) ...wings];
  final bounds = _connectionBounds(allPoints)
      .inflate(strokeWidth.toDouble() / 2);
  final path = StringBuffer('M${points.first.dx} ${points.first.dy}');
  for (final point in points.skip(1)) {
    path.write(' L${point.dx} ${point.dy}');
  }
  if (link['arrow'] == true) {
    path.write(
      ' M${wings[0].dx} ${wings[0].dy} L${tip.dx} ${tip.dy} L${wings[1].dx} ${wings[1].dy}',
    );
  }
  final rawStroke = link['stroke'];
  final stroke =
      rawStroke is String && RegExp(r'^#[0-9a-fA-F]{6}$').hasMatch(rawStroke)
      ? rawStroke
      : '#222222';
  return graphic.copyWith(
    svg:
        '<svg xmlns="http://www.w3.org/2000/svg"$reveal width="${bounds.width}" height="${bounds.height}" viewBox="${bounds.left} ${bounds.top} ${bounds.width} ${bounds.height}"><path d="$path" stroke="$stroke" stroke-width="$strokeWidth" stroke-linecap="round" stroke-linejoin="round" fill="none"/></svg>',
    x: bounds.left,
    y: bounds.top,
    width: bounds.width,
    height: bounds.height,
    rotation: 0,
    sourceJson: {
      ...graphic.sourceJson,
      'FlutterConnection': {
        ...link,
        'routeValid': true,
        if (link['routing'] == separatedConnectionRouting)
          'resolvedPath': [
            for (final p in points) [p.dx, p.dy],
          ],
        'resolvedFromPort': [points.first.dx, points.first.dy],
        'resolvedToPort': [points.last.dx, points.last.dy],
      },
    },
  );
}
