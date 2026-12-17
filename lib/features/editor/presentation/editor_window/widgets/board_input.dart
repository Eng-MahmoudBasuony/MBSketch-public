part of '../bindings/board_view.dart';

class _BoardInput extends StatelessWidget {
  const _BoardInput({
    required this.window,
    required this.media,
    required this.artwork,
    required this.state,
    required this.fit,
    required this.viewport,
    required this.child,
  });
  final EditorSession window;
  final MediaImportActions media;
  final ArtworkActions artwork;
  final EditorState state;
  final double fit;
  final Size viewport;
  final Widget child;

  void _select(TapUpDetails details) {
    final point = details.localPosition / fit;
    if (window.drawingOrder.state.active) {
      window.drawingOrder.chooseAt(point);
      return;
    }
    final hit = state.scene.graphics.reversed
        .where((g) => g.visible && graphicContains(g, point))
        .firstOrNull;
    final keyboard = HardwareKeyboard.instance;
    window.selectOnBoard(
      hit?.id,
      additive:
          keyboard.isShiftPressed ||
          keyboard.isControlPressed ||
          keyboard.isMetaPressed,
    );
  }

  void _edit() {
    final selected = state.scene.graphics
        .where((g) => state.selection.contains(g.id))
        .firstOrNull;
    if (selected?.text != null) {
      window.guarded(() => media.textEditor(selected));
    } else if (selected != null &&
        ImageElement.of(selected) != null &&
        !selected.locked) {
      window.guarded(() => media.imageSettings(selected));
    }
  }

  @override
  Widget build(BuildContext context) {
    final blocked = window.preview || window.drawingOrder.state.active;
    return GestureDetector(
      dragStartBehavior: DragStartBehavior.down,
      onTapUp: window.preview ? null : _select,
      onDoubleTap: blocked ? null : _edit,
      onPanStart: blocked
          ? null
          : (d) => window.boardGestures.start(
              d,
              state: state,
              viewport: viewport,
              fit: fit,
              moveOnly: window.drawing.state.moveOnly,
            ),
      onPanUpdate: blocked
          ? null
          : (d) => window.boardGestures.update(
              d,
              viewport: viewport,
              fit: fit,
              snap: window.snap,
            ),
      onPanEnd: blocked ? null : (_) => window.boardGestures.end(),
      onPanCancel: blocked ? null : window.boardGestures.end,
      onSecondaryTapUp: blocked
          ? null
          : (d) => artwork.showContext(d.globalPosition),

      child: child,
    );
  }
}
