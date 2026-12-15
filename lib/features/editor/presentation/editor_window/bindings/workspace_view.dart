import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../../app/lifecycle/native_command_scope_cubit.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../camera_workspace/presentation/camera_editor/widgets/camera_canvas.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../design_system/presentation/widgets/project_ink_palette.dart';
import '../../../../drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import '../../../../layers/presentation/layer_panel/layers_workspace.dart';
import '../../../../segment_preview/domain/preview_range.dart';
import '../../../../timeline_view/presentation/timeline/workspace_split.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import '../widgets/document_shortcut_scope.dart';
import '../widgets/editor_tools_actions.dart';
import '../widgets/native_app_menu.dart';
import 'board_view.dart';
import 'camera_actions.dart';
import 'document_shortcuts.dart';
import 'drawing_order_actions.dart';
import 'editor_commands.dart';
import 'header_actions.dart';
import 'home_actions.dart';
import 'media_import_actions.dart';
import 'playback_actions.dart';
import 'project_actions.dart';
import 'scene_actions.dart';
import 'selection_actions.dart';

final class WorkspaceView {
  WorkspaceView({
    required this._window,
    required this._board,
    required this._camera,
    required this._order,
    required this._commands,
    required this._header,
    required this._home,
    required this._media,
    required this._playback,
    required this._projects,
    required this._scenes,
    required this._selection,
  });

  final EditorSession _window;
  final BoardView _board;
  final CameraActions _camera;
  final DrawingOrderActions _order;
  final EditorCommands _commands;
  final HeaderActions _header;
  final HomeActions _home;
  final MediaImportActions _media;
  final PlaybackActions _playback;
  final ProjectActions _projects;
  final SceneActions _scenes;
  final SelectionActions _selection;

  bool? _reportedWorkspace;

  Widget editorPresentation() {
    // These consumers do not depend on layer selection. Keep their widget
    // identity within this presentation build; owner setState/theme changes
    // still create fresh content, and timeline document/scope inputs invalidate.
    final libraryPanel = _window.library();
    EditorState? timelineState;
    Widget? timelinePanel;
    return BlocBuilder<EditorCubit, EditorState>(
      bloc: _window.editor,
      builder: (context, s) {
        final previous = timelineState;
        if (_window.launched &&
            (previous == null ||
                !identical(previous.project, s.project) ||
                !identical(previous.plan, s.plan) ||
                previous.sceneIndex != s.sceneIndex ||
                previous.busy != s.busy)) {
          timelinePanel = _window.timeline(s);
          timelineState = s;
        }
        if (_reportedWorkspace != _window.launched) {
          _reportedWorkspace = _window.launched;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_window.mounted) {
              _window.widget.onWorkspaceChanged?.call(_window.launched);
            }
          });
        }
        final content = Scaffold(
          key: _window.scaffoldKey,
          drawer: SizedBox(width: 300, child: Drawer(child: libraryPanel)),
          onEndDrawerChanged: (open) =>
              _window.updateView(() => _window.toolsDrawerOpen = open),
          endDrawer: SizedBox(
            width: 310,
            child: Drawer(
              child: actions(s, revealVisible: _window.toolsDrawerOpen),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                _header.topBar(s),
                Expanded(
                  child: !_window.launched
                      ? _home.launch()
                      : editorBody(
                          s,
                          libraryPanel: libraryPanel,
                          timelinePanel: timelinePanel!,
                        ),
                ),
              ],
            ),
          ),
        );
        // Draft choices update native command availability without rebuilding the
        // cached document presentation or moving its focus attachments.
        return BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
          bloc: _window.drawingOrder,
          builder: (_, _) {
            final primary = _commands.nativeCommands(s);
            return BlocBuilder<
              NativeCommandScopeCubit,
              NativeCommandScopeState
            >(
              bloc: _window.nativeCommandScope,
              builder: (_, scope) => NativeAppMenu(
                commands: scope.active
                    ? {
                        ...scope.commands,
                        'About MBSketch': primary['About MBSketch'],
                        'What’s New': primary['What’s New'],
                      }
                    : primary,
                commandScopeActive: scope.active ? true : null,
                child: content,
              ),
            );
          },
        );
      },
    );
  }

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

  Widget editorBody(
    EditorState s, {
    required Widget libraryPanel,
    required Widget timelinePanel,
  }) => DocumentShortcutScope(
    bindings: _shortcuts(),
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
                    _window.icon(
                      Icons.photo_library,
                      'Library',
                      () => _window.scaffoldKey.currentState?.openDrawer(),
                    ),
                    const Spacer(),
                    _window.icon(
                      Icons.tune,
                      'Actions',
                      () => _window.scaffoldKey.currentState?.openEndDrawer(),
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
                      if (_window.cameraDraft != null &&
                          !_camera.cameraEditingModal)
                        SizedBox(
                          width: box.maxWidth < 900 ? 250 : 320,
                          child: _camera.cameraInspector(),
                        )
                      else if (wide && _window.showLibrary)
                        SizedBox(width: 280, child: libraryPanel),
                      Expanded(
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child:
                              _window.cameraDraft == null ||
                                  _camera.cameraEditingModal
                              ? _board.board(s)
                              : CameraCanvas(
                                  draft: _window.cameraDraft!,
                                  renderer: _window.renderer,
                                  clock: _window.cameraPreview.clock,
                                  previewing: _window.cameraPreview.playing,
                                ),
                        ),
                      ),
                      if (wide && _window.showActions)
                        SizedBox(
                          width: 300,
                          child: actions(
                            s,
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
  Widget actions(
    EditorState s, {
    bool revealVisible = false,
    bool headerOwnsCommands = false,
  }) => LayoutBuilder(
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
              onSave: () => _window.guarded(() async {
                await _projects.save(asCopy: true);
              }),
              onPreview: s.busy || _window.cameraDraft != null
                  ? null
                  : () => _window.guarded(() => _playback.startPreview()),
              onExport:
                  s.busy || _window.exporting || _window.cameraDraft != null
                  ? null
                  : () => _window.guarded(_window.export),
              onSceneSettings: () => _window.guarded(_scenes.sceneSettings),
              onProjectSettings: () => _window.guarded(_scenes.projectSettings),
            ),
          ],
          Expanded(
            child: LayersWorkspace(
              panel: _window.layerPanel,
              state: s,
              visible: revealVisible,
              onOrderChoice: _window.drawingOrder.state.active
                  ? _window.drawingOrder.choose
                  : null,
              onImage: (g) => _window.guarded(() => _media.imageSettings(g)),
              onText: (g) => _window.guarded(() => _media.textEditor(g)),
              onReveal: (ids) =>
                  _selection.zoomToSelection(s.copyWith(selection: ids)),
              onPreview: (ids) => _window.guarded(() async {
                final plan = _window.editor.state.plan;
                if (plan == null) return;
                await _playback.startPreview(
                  range: PreviewRange.selected(
                    plan,
                    _window.editor.state.sceneIndex,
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
  Widget colorPicker(
    int selected,
    ValueChanged<int> onChanged, {
    bool includeGraphite = false,
  }) => ProjectInkPalette(
    selected: selected,
    onChanged: onChanged,
    includeGraphite: includeGraphite,
  );
}
