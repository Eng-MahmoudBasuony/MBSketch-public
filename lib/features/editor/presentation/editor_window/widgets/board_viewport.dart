part of '../bindings/board_view.dart';

class _BoardViewport extends StatelessWidget {
  const _BoardViewport({
    required this.window,
    required this.media,
    required this.artwork,
    required this.order,
    required this.state,
    required this.plan,
    required this.drawingEnabled,
  });
  final EditorSession window;
  final MediaImportActions media;
  final ArtworkActions artwork;
  final DrawingOrderActions order;
  final EditorState state;
  final ProjectPlan? plan;
  final bool drawingEnabled;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final plan = this.plan;
      if (plan == null) {
        return const Center(child: AppProgressIndicator());
      }
      final size = plan.project.settings.size;
      final fit = math
          .min(
            (box.maxWidth - 40) / size.width,
            (box.maxHeight - 70) / size.height,
          )
          .clamp(.01, 2.0);
      final display = size * fit;
      window.boardFit = fit;
      window.boardDisplay = display;
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: window.preview || drawingEnabled
            ? null
            : () {
                if (window.drawingOrder.state.active) return;
                window.drawing.cancelMoveOnly();
                window.selectOnBoard(null);
              },
        child: Center(
          child: InteractiveViewer(
            transformationController: window.transform,
            minScale: .2,
            maxScale: 8,
            boundaryMargin: const EdgeInsets.all(600),
            panEnabled:
                !drawingEnabled &&
                (state.selection.isEmpty ||
                    window.preview ||
                    window.drawingOrder.state.active),
            scaleEnabled: !drawingEnabled,
            child: DrawingSurface(
              cubit: window.drawing,
              sceneId: state.scene.id,
              boardSize: size,
              fit: fit,
              enabled: drawingEnabled,
              onStroke: (stroke) => window.editor.add(
                DrawingGeometry.graphic(
                  stroke,
                  name: context.localizeMessage(drawingToolLabel(stroke.tool)),
                ),
              ),
              child: _BoardInput(
                window: window,
                media: media,
                artwork: artwork,
                state: state,
                fit: fit,
                viewport: box.biggest,
                child: order.orderSurface(
                  state,
                  fit,
                  display,
                  _BoardScene(
                    window: window,
                    state: state,
                    plan: plan,
                    fit: fit,
                    display: display,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
