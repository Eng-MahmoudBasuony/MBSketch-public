part of '../bindings/board_view.dart';

class _BoardScene extends StatelessWidget {
  const _BoardScene({
    required this.window,
    required this.plan,
    required this.state,
    required this.fit,
    required this.display,
  });
  final EditorSession window;
  final ProjectPlan plan;
  final EditorState state;
  final double fit;
  final Size display;
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: display,
      painter: ScenePainter(
        renderer: window.renderer,
        plan: plan,
        time: window.time,
        clock: window.preview ? window.previewTime : null,
        editorScene: window.preview ? null : state.sceneIndex,
        editorSceneId: window.preview ? null : state.scene.id,
        selection: state.selection,
        guideX: window.boardGestures.guideX,
        guideY: window.boardGestures.guideY,
        handleDistance: 24 / (fit * window.transform.value.getMaxScaleOnAxis()),
      ),
    ),
  );
}
