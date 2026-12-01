import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../../core/document/domain/project.dart';
import '../../../../../core/rendering/renderer.dart';
import '../../../../../core/rendering/board_background_painter.dart';
import '../../../../../core/rendering/timeline.dart';

/// Editor-only guide, painted after the shared artwork renderer. The clock
/// repaints this boundary directly; no editor viewport or export state changes.
class FocusCanvas extends CustomPainter {
  FocusCanvas({
    required this.renderer,
    required this.settings,
    required this.plan,
    required this.clock,
    required this.moving,
    required this.frame,
    required this.accent,
  }) : super(repaint: clock);
  final DoodleRenderer renderer;
  final ProjectSettings settings;
  final ScenePlan plan;
  final ValueNotifier<double> clock;
  final bool moving;
  final Rect? frame;
  final Color accent;
  @override
  void paint(Canvas canvas, Size size) {
    final board = settings.size;
    if (settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    }
    canvas.save();
    final bounds = !moving && frame != null
        ? (Offset.zero & board).expandToInclude(frame!)
        : Offset.zero & board;
    final scale =
        math.min(size.width / bounds.width, size.height / bounds.height) *
        (!moving ? .92 : 1);
    canvas.translate(
      (size.width - bounds.width * scale) / 2,
      (size.height - bounds.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(-bounds.left, -bounds.top);
    canvas.save();
    canvas.clipRect(Offset.zero & board);
    renderer.paintScene(
      canvas,
      settings,
      plan,
      clock.value,
      editing: !moving,
      showHand: moving,
    );
    canvas.restore();
    if (!moving && frame != null) {
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & board)
        ..addRect(frame!);
      canvas.drawPath(
        path,
        Paint()..color = Colors.black.withValues(alpha: .18),
      );
      canvas.drawRect(
        frame!,
        Paint()
          ..color = accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / scale,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FocusCanvas old) =>
      old.plan != plan ||
      old.moving != moving ||
      old.frame != frame ||
      old.accent != accent;
}
