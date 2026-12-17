part of '../element_exit_dialog.dart';

class _ExitPreviewPainter extends CustomPainter {
  _ExitPreviewPainter(this.renderer, this.settings, this.plan, this.time);
  final DoodleRenderer renderer;
  final ProjectSettings settings;
  final ScenePlan plan;
  final double time;
  @override
  void paint(Canvas canvas, Size size) {
    if (settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    }
    canvas.save();
    canvas.scale(
      size.width / settings.size.width,
      size.height / settings.size.height,
    );
    renderer.paintScene(canvas, settings, plan, time, showHand: false);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ExitPreviewPainter old) =>
      old.plan != plan || old.time != time || old.settings != settings;
}
