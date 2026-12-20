import 'dart:math' as math;
import 'dart:ui';

import '../../../../core/document/domain/board_action.dart';
import '../../../../core/document/domain/graphic_connections.dart';
import '../../../../core/document/domain/project.dart';
import 'diagram_arrow.dart';

bool _arrow(Map row, bool right) {
  final arrow = readArrow(row, straightOnly: true);
  return arrow != null &&
      arrow.start.dy == arrow.tip.dy &&
      (right ? arrow.start.dx < arrow.tip.dx : arrow.start.dx > arrow.tip.dx);
}

typedef TransferLayout = ({Graphic arrow, Graphic file});

/// Fit the editable file above the live connector and reserve a margin for
/// the arrowhead. Reject collisions instead of displacing unrelated ink.
TransferLayout? fitTransfer({
  required Graphic from,
  required Graphic to,
  required Graphic file,
  required Graphic first,
  required Graphic second,
  required Map firstRow,
  required Map secondRow,
  required List<Graphic> graphics,
  required Size canvas,
}) {
  final right = from.rect.center.dx < to.rect.center.dx;
  if (!_arrow(firstRow, right) ||
      !_arrow(secondRow, right) ||
      first.color != second.color ||
      (first.rect.center.dy - second.rect.center.dy).abs() > 4) {
    return null;
  }
  final left = right ? from : to, rightDevice = right ? to : from;
  final a = first.x < second.x ? first : second;
  final b = a == first ? second : first;
  final start = left.rect.right, end = rightDevice.x;
  if (end - start < file.width + 32 ||
      (a.x - start).abs() > 24 ||
      (b.rect.right - end).abs() > 24 ||
      (a.rect.right - file.x).abs() > 24 ||
      (b.x - file.rect.right).abs() > 24 ||
      !file.rect.contains(Offset(file.rect.center.dx, a.rect.center.dy))) {
    return null;
  }

  final stroke =
      '#${first.color.toRadixString(16).padLeft(8, '0').substring(2)}';
  final attached = first.copyWith(
    name: 'Transfer',
    sourceJson: {
      ...first.sourceJson,
      'FlutterConnection': {
        'from': from.id,
        'to': to.id,
        'stroke': stroke,
        'arrow': true,
        boardArrowKey: true,
      },
    },
  );
  final arrow = resolveGraphicConnections([from, to, attached]).last;
  final center = (start + end) / 2;
  final reserved = {from.id, to.id, file.id, first.id, second.id};
  final obstacles = graphics
      .where((g) => !reserved.contains(g.id))
      .map((g) => g.rect.inflate(6))
      .toList();
  if (arrow.rect.bottom > canvas.height || obstacles.any(arrow.rect.overlaps)) {
    return null;
  }
  // Preserve aspect ratio and legibility in a narrow lane below a heading.
  for (final factor in [1.0, .95, .9, .85, .8]) {
    final width = file.width * factor, height = file.height * factor;
    final top = math.min(file.y, arrow.y - height - 12);
    final placed = file.copyWith(
      sourceJson: {...file.sourceJson, boardArrowKey: true},
      x: center - width / 2,
      y: top,
      width: width,
      height: height,
    );
    if (top >= 0 &&
        placed.rect.right <= canvas.width &&
        !obstacles.any(placed.rect.overlaps)) {
      return (arrow: arrow, file: placed);
    }
  }
  return null;
}
