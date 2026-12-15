import 'dart:async';

import 'package:flutter/widgets.dart';

/// Tracks one drag. The strip owns the scroll controller and stops the
/// timer on leave, drop, cancellation and teardown.
final class TimelineEdgeScroll {
  TimelineEdgeScroll({
    required this.scroll,
    required this.viewport,
    required this.canScroll,
    required this.locate,
  });
  final ScrollController scroll;
  final GlobalKey viewport;
  final bool Function() canScroll;
  final ValueChanged<Offset> locate;
  Timer? _edgeTimer;
  Offset? _pointer;

  bool get active => _edgeTimer != null;
  void stop() {
    _edgeTimer?.cancel();
    _edgeTimer = null;
    _pointer = null;
  }

  void move(Offset point) {
    _pointer = point;
    locate(point);
    _edgeTimer ??= Timer.periodic(const Duration(milliseconds: 16), (_) {
      if (!canScroll() || _pointer == null || !scroll.hasClients) return;
      final box = viewport.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) return;
      final x = box.globalToLocal(_pointer!).dx;
      final delta = _edgeDelta(x, box.size.width);
      final direction = scroll.position.axisDirection == AxisDirection.left
          ? -1
          : 1;
      final next = (scroll.offset + delta * direction).clamp(
        0.0,
        scroll.position.maxScrollExtent,
      );
      if (next != scroll.offset) {
        scroll.jumpTo(next);
        final point = _pointer;
        if (point != null) locate(point);
      }
    });
  }

  double _edgeDelta(double x, double width) {
    const edge = 48.0;
    const step = 12.0;
    if (x < edge) return -step * (1 - x / edge).clamp(0, 1);
    if (x > width - edge) return step * (1 - (width - x) / edge).clamp(0, 1);
    return 0;
  }
}
