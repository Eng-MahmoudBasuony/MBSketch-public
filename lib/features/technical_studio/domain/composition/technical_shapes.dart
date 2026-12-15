part of 'technical_board_composer.dart';

extension _TechnicalShapes on _BoardBuilder {
  Graphic frame(
    Rect rect, {
    required String name,
    int fill = 0xffffffff,
    int stroke = technicalInk,
    String? group,
    double radius = 12,
    double duration = .35,
  }) {
    final graphic = Graphic(
      name: name,
      groupId: group,
      x: rect.left,
      y: rect.top,
      width: rect.width,
      height: rect.height,
      duration: duration,
      svg:
          '<svg xmlns="http://www.w3.org/2000/svg" width="${rect.width}" height="${rect.height}" viewBox="0 0 ${rect.width} ${rect.height}"><rect x="2" y="2" width="${rect.width - 4}" height="${rect.height - 4}" rx="$radius" fill="${_hex(fill)}" stroke="${_hex(stroke)}" stroke-width="2.4"/></svg>',
    );
    graphics.add(graphic);
    return graphic;
  }

  void line(
    Offset from,
    Offset to,
    int color, {
    bool arrow = false,
    String? group,
  }) {
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    final wings = [
      for (final turn in [-.5, .5])
        to - Offset(math.cos(angle + turn), math.sin(angle + turn)) * 12,
    ];
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..lineTo(to.dx, to.dy);
    if (arrow) {
      path
        ..moveTo(wings[0].dx, wings[0].dy)
        ..lineTo(to.dx, to.dy)
        ..lineTo(wings[1].dx, wings[1].dy);
    }
    final bounds = path.getBounds().inflate(1.5);
    final a = from - bounds.topLeft, b = to - bounds.topLeft;
    final localWings = [for (final point in wings) point - bounds.topLeft];
    graphics.add(
      Graphic(
        name: t(
          arrow ? 'Connector' : 'Underline',
          arrow ? 'سهم توضيحي' : 'خط توضيحي',
        ),
        groupId: group,
        x: bounds.left,
        y: bounds.top,
        width: bounds.width,
        height: bounds.height,
        duration: .25,
        svg:
            '<svg xmlns="http://www.w3.org/2000/svg" width="${bounds.width}" height="${bounds.height}"><g fill="none" stroke="${_hex(color)}" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><line x1="${a.dx}" y1="${a.dy}" x2="${b.dx}" y2="${b.dy}"/>${arrow ? '<polyline points="${localWings[0].dx},${localWings[0].dy} ${b.dx},${b.dy} ${localWings[1].dx},${localWings[1].dy}"/>' : ''}</g></svg>',
      ),
    );
  }

  Graphic surface(
    Rect rect, {
    required String name,
    required int fill,
    required int stroke,
    double radius = 12,
    String? group,
    double duration = .35,
  }) {
    final graphic = Graphic(
      name: name,
      groupId: group,
      x: rect.left,
      y: rect.top,
      width: rect.width,
      height: rect.height,
      duration: duration,
      svg: technicalSurfaceSvg(
        rect.size,
        fill: fill,
        stroke: stroke,
        radius: radius,
      ),
    );
    graphics.add(graphic);
    return graphic;
  }

  Graphic curve(
    Offset from,
    Offset to,
    int ink, {
    String? group,
    Offset? arrival,
    List<Offset> via = const [],
  }) {
    final shape = technicalConnector(from, to, ink, arrival: arrival, via: via);
    final graphic = Graphic(
      name: t('Connector', 'سهم توضيحي'),
      groupId: group,
      x: shape.bounds.left,
      y: shape.bounds.top,
      width: shape.bounds.width,
      height: shape.bounds.height,
      duration: .4,
      svg: shape.svg,
    );
    graphics.add(graphic);
    return graphic;
  }
}
