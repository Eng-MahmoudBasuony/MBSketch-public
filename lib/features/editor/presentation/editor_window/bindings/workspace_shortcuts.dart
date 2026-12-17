part of 'workspace_view.dart';

extension _WorkspaceShortcuts on WorkspaceView {
  Map<ShortcutActivator, VoidCallback> _shortcuts() {
    if (_window.drawingOrder.state.active) {
      return documentShortcuts(
        commands: {
          LogicalKeyboardKey.keyZ: () =>
              _order.editDrawingOrder(_window.drawingOrder.undoChoice),
        },
        plainKeys: {LogicalKeyboardKey.escape: _order.cancelDrawingOrder},
      );
    }
    return documentShortcuts(
      commands: {
        LogicalKeyboardKey.keyS: () => _window.guarded(() async {
          await _projects.save();
        }),
        LogicalKeyboardKey.keyZ: _window.editor.undo,
        LogicalKeyboardKey.keyC: _window.editor.copy,
        LogicalKeyboardKey.keyX: _window.editor.cut,
        LogicalKeyboardKey.keyV: _window.editor.paste,
        LogicalKeyboardKey.keyA: _selection.selectAllWithoutReveal,
      },
      shiftedCommands: {
        LogicalKeyboardKey.keyS: () => _window.guarded(() async {
          await _projects.save(asCopy: true);
        }),
        LogicalKeyboardKey.keyZ: _window.editor.redo,
      },
      plainKeys: {
        LogicalKeyboardKey.delete: _window.editor.deleteSelection,
        LogicalKeyboardKey.space: _playback.togglePlay,
        LogicalKeyboardKey.arrowLeft: () =>
            _window.editor.moveSelection(const Offset(-1, 0)),
        LogicalKeyboardKey.arrowRight: () =>
            _window.editor.moveSelection(const Offset(1, 0)),
        LogicalKeyboardKey.arrowUp: () =>
            _window.editor.moveSelection(const Offset(0, -1)),
        LogicalKeyboardKey.arrowDown: () =>
            _window.editor.moveSelection(const Offset(0, 1)),
      },
    );
  }
}
