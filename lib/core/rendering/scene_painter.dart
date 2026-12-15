part of 'renderer.dart';

class ScenePainter extends CustomPainter {
  ScenePainter({
    required this.renderer,
    required this.plan,
    required double time,
    this.editorScene,
    this.editorSceneId,
    this.selection = const {},
    this.guideX,
    this.guideY,
    this.handleDistance = 24,
    this.clock,
  }) : // Keep the public named time argument while exposing a live getter.
       // ignore: prefer_initializing_formals
       _time = time,
       super(repaint: clock);
  final DoodleRenderer renderer;
  final ProjectPlan plan;
  final double _time;
  double get time => clock?.value ?? _time;
  final ValueListenable<double>? clock;
  final int? editorScene;
  final String? editorSceneId;
  final Set<String> selection;
  final double? guideX, guideY;
  final double handleDistance;
  @override
  void paint(Canvas canvas, Size size) {
    if (plan.project.settings.isTransparent) {
      BoardBackgroundPainter.checkerboard(canvas, size);
    }
    if (editorScene == null && editorSceneId == null) {
      renderer.paintProject(canvas, size, plan, time);
      return;
    }
    // The editor can advance before its asynchronous plan rebuild finishes.
    // Resolve against this plan's scene identities, never a newer list index.
    final sceneIndex = editorSceneId == null
        ? editorScene!
        : plan.segments.indexWhere((s) => s.plan.scene.id == editorSceneId);
    final sourceSize = plan.project.settings.size;
    canvas.save();
    canvas.scale(
      size.width / sourceSize.width,
      size.height / sourceSize.height,
    );
    canvas.clipRect(Offset.zero & sourceSize);
    if (sceneIndex < 0 || sceneIndex >= plan.segments.length) {
      BoardBackgroundPainter.paint(canvas, sourceSize, plan.project.settings);
      canvas.restore();
      return;
    }
    final scene = plan.segments[sceneIndex].plan;
    renderer.paintScene(
      canvas,
      plan.project.settings,
      scene,
      0,
      editing: true,
      showHand: false,
    );
    for (final g in scene.scene.graphics.where(
      (g) => selection.contains(g.id) && g.visible,
    )) {
      final corners = graphicCorners(g, inflate: 3);
      final outline = Path()..addPolygon(corners, true);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xff2196f3);
      canvas.drawPath(outline, paint);
      for (final p
          in selection.length == 1 && !g.locked ? <Offset>[] : corners) {
        canvas.drawRect(
          Rect.fromCenter(center: p, width: 7, height: 7),
          Paint()..color = const Color(0xff2196f3),
        );
      }
      if (selection.length == 1 && !g.locked) {
        final handleSize = handleDistance * 7 / 24;
        for (final handle in ResizeHandle.values) {
          final rect = Rect.fromCenter(
            center: handle.point(g),
            width: handleSize,
            height: handleSize,
          );
          canvas.drawRect(rect, Paint()..color = const Color(0xffffffff));
          canvas.drawRect(rect, paint);
        }
        final topCenter = (corners[0] + corners[1]) / 2;
        final rotationHandle = graphicRotationHandle(g, handleDistance);
        canvas.drawLine(topCenter, rotationHandle, paint);
        canvas.drawCircle(
          rotationHandle,
          5,
          Paint()
            ..color = const Color(0xffffffff)
            ..style = PaintingStyle.fill,
        );
        canvas.drawCircle(rotationHandle, 5, paint);
      }
    }
    final guidePaint = Paint()
      ..color = const Color(0xff2196f3)
      ..strokeWidth = 1;
    if (guideX != null) {
      canvas.drawLine(
        Offset(guideX!, 0),
        Offset(guideX!, sourceSize.height),
        guidePaint,
      );
    }
    if (guideY != null) {
      canvas.drawLine(
        Offset(0, guideY!),
        Offset(sourceSize.width, guideY!),
        guidePaint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(ScenePainter old) =>
      old.plan != plan ||
      old.time != time ||
      old.clock != clock ||
      old.editorScene != editorScene ||
      old.editorSceneId != editorSceneId ||
      old.selection != selection ||
      old.guideX != guideX ||
      old.guideY != guideY ||
      old.handleDistance != handleDistance;
}
