part of '../bindings/workspace_view.dart';

class _WorkspaceActions extends StatelessWidget {
  const _WorkspaceActions({
    required this.workspace,
    required this.state,
    required this.revealVisible,
    this.headerOwnsCommands = false,
  });
  final WorkspaceView workspace;
  final EditorState state;
  final bool revealVisible, headerOwnsCommands;
  @override
  Widget build(BuildContext context) {
    final window = workspace._window;
    return LayoutBuilder(
      builder: (context, box) => Material(
        child: Column(
          children: [
            if (!headerOwnsCommands) ...[
              Padding(
                padding: EdgeInsets.all(12),
                child: AppText(
                  context.l10n.action,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              EditorToolsActions(
                expanded: box.maxHeight >= EditorToolsActions.expandedHeight,
                onSave: () => window.guarded(() async {
                  await workspace._projects.save(asCopy: true);
                }),
                onPreview: state.busy || window.cameraDraft != null
                    ? null
                    : () => window.guarded(
                        () => workspace._playback.startPreview(),
                      ),
                onExport:
                    state.busy || window.exporting || window.cameraDraft != null
                    ? null
                    : () => window.guarded(window.export),
                onSceneSettings: () =>
                    window.guarded(workspace._scenes.sceneSettings),
                onProjectSettings: () =>
                    window.guarded(workspace._scenes.projectSettings),
              ),
            ],
            Expanded(
              child: LayersWorkspace(
                panel: window.layerPanel,
                state: state,
                visible: revealVisible,
                onOrderChoice: window.drawingOrder.state.active
                    ? window.drawingOrder.choose
                    : null,
                onImage: (g) =>
                    window.guarded(() => workspace._media.imageSettings(g)),
                onText: (g) =>
                    window.guarded(() => workspace._media.textEditor(g)),
                onReveal: (ids) => workspace._selection.zoomToSelection(
                  state.copyWith(selection: ids),
                ),
                onPreview: (ids) => window.guarded(() async {
                  final plan = window.editor.state.plan;
                  if (plan == null) return;
                  await workspace._playback.startPreview(
                    range: PreviewRange.selected(
                      plan,
                      window.editor.state.sceneIndex,
                      ids,
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
