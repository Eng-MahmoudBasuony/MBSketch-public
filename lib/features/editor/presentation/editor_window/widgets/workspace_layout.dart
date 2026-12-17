part of '../bindings/workspace_view.dart';

class _WorkspaceLayout extends StatelessWidget {
  const _WorkspaceLayout({
    required this.workspace,
    required this.state,
    required this.libraryPanel,
    required this.timelinePanel,
  });
  final WorkspaceView workspace;
  final EditorState state;
  final Widget libraryPanel, timelinePanel;
  @override
  Widget build(BuildContext context) {
    final window = workspace._window;
    final camera = workspace._camera;
    return DocumentShortcutScope(
      bindings: workspace._shortcuts(),
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 1100;
            return Column(
              children: [
                if (!wide)
                  Row(
                    children: [
                      window.icon(
                        Icons.photo_library,
                        'Library',
                        () => window.scaffoldKey.currentState?.openDrawer(),
                      ),
                      const Spacer(),
                      window.icon(
                        Icons.tune,
                        'Actions',
                        () => window.scaffoldKey.currentState?.openEndDrawer(),
                      ),
                    ],
                  ),
                Expanded(
                  child: WorkspaceSplit(
                    minTimelineHeight: box.maxWidth < 600
                        ? 400
                        : box.maxWidth < 1100
                        ? 300
                        : 220,
                    canvas: Row(
                      children: [
                        if (window.cameraDraft != null &&
                            !camera.cameraEditingModal)
                          SizedBox(
                            width: box.maxWidth < 900 ? 250 : 320,
                            child: camera.cameraInspector(),
                          )
                        else if (wide && window.showLibrary)
                          SizedBox(width: 280, child: libraryPanel),
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child:
                                window.cameraDraft == null ||
                                    camera.cameraEditingModal
                                ? workspace._board.board(state)
                                : CameraCanvas(
                                    draft: window.cameraDraft!,
                                    renderer: window.renderer,
                                    clock: window.cameraPreview.clock,
                                    previewing: window.cameraPreview.playing,
                                  ),
                          ),
                        ),
                        if (wide && window.showActions)
                          SizedBox(
                            width: 300,
                            child: _WorkspaceActions(
                              workspace: workspace,
                              state: state,
                              revealVisible: true,
                              headerOwnsCommands:
                                  !HeaderMenuTokens.usesCompactEditor(
                                    box.maxWidth,
                                    MediaQuery.textScalerOf(context).scale(1),
                                  ),
                            ),
                          ),
                      ],
                    ),
                    timeline: Directionality(
                      textDirection: TextDirection.ltr,
                      child: timelinePanel,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
