import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../../core/rendering/timeline_layout.dart';
import '../../../../segment_preview/domain/preview_range.dart';
import '../timeline_view_cubit.dart';

CustomPainter timelineRulerPainter(
  TimelineLayout layout,
  Color color, {
  double start = 0,
  double? end,
  String? fontFamily,
}) => _Ruler(layout, color, start: start, end: end, fontFamily: fontFamily);

class _Ruler extends CustomPainter {
  const _Ruler(
    this.layout,
    this.color, {
    required this.start,
    required this.end,
    required this.fontFamily,
  });
  final String? fontFamily;
  final double start;
  final double? end;
  final TimelineLayout layout;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (
      var t = (start / layout.tickInterval).floor() * layout.tickInterval;
      t <=
          (end ?? layout.realWidth / layout.pixelsPerSecond) +
              layout.tickInterval;
      t += layout.tickInterval
    ) {
      final x = t * layout.pixelsPerSecond;
      canvas.drawLine(Offset(x, 18), Offset(x, 24), paint);
      for (var minor = 1; minor < 5; minor++) {
        final px =
            (t + layout.tickInterval * minor / 5) * layout.pixelsPerSecond;
        canvas.drawLine(
          Offset(px, 21),
          Offset(px, 24),
          paint..color = color.withValues(alpha: .4),
        );
      }
      paint.color = color;
      final seconds = t.round();
      final label = TextPainter(
        text: TextSpan(
          text: layout.tickInterval < 1
              ? t.toStringAsFixed(1)
              : '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
          style: TextStyle(fontSize: 11, color: color, fontFamily: fontFamily),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(x + 3, 0));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_Ruler old) => old.layout != layout || old.color != color;
}

class TimelineOverlayPainter extends CustomPainter {
  TimelineOverlayPainter(
    this.clock,
    this.clockOffset,
    this.view,
    this.range,
    this.color,
    this.head,
  ) : super(repaint: clock);
  final ValueListenable<double>? clock;
  final double clockOffset;
  final TimelineViewState view;
  final PreviewRange? range;
  final Color color, head;
  @override
  void paint(Canvas canvas, Size size) {
    double x(double time) => (time - view.start) / view.span * size.width;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (range != null) {
      canvas.drawRect(
        Rect.fromLTRB(x(range!.start), 28, x(range!.end), size.height),
        Paint()..color = color.withValues(alpha: .10),
      );
      final edges = Paint()
        ..color = color
        ..strokeWidth = 1.5;
      for (final t in [range!.start, range!.end]) {
        canvas.drawLine(Offset(x(t), 0), Offset(x(t), size.height), edges);
      }
    }
    if (clock != null) {
      final px = x(clock!.value + clockOffset);
      canvas.drawLine(
        Offset(px, 0),
        Offset(px, size.height),
        Paint()
          ..color = head
          ..strokeWidth = 1.5,
      );
      canvas.drawPath(
        Path()
          ..moveTo(px - 7, 0)
          ..lineTo(px + 7, 0)
          ..lineTo(px + 7, 9)
          ..lineTo(px, 14)
          ..lineTo(px - 7, 9)
          ..close(),
        Paint()..color = head,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TimelineOverlayPainter old) =>
      old.clock != clock ||
      old.clockOffset != clockOffset ||
      old.view != view ||
      old.range != range ||
      old.color != color ||
      old.head != head;
}
