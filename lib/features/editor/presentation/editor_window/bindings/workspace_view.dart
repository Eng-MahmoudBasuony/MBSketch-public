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

part 'workspace_shortcuts.dart';
part '../widgets/workspace_actions.dart';
part '../widgets/workspace_layout.dart';
part '../widgets/workspace_command_menu.dart';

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
              child: _WorkspaceActions(
                workspace: this,
                state: s,
                revealVisible: _window.toolsDrawerOpen,
              ),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                _header.topBar(s),
                Expanded(
                  child: !_window.launched
                      ? _home.launch()
                      : _WorkspaceLayout(
                          workspace: this,
                          state: s,
                          libraryPanel: libraryPanel,
                          timelinePanel: timelinePanel!,
                        ),
                ),
              ],
            ),
          ),
        );
        return _WorkspaceCommandMenu(
          window: _window,
          commands: _commands,
          state: s,
          child: content,
        );
      },
    );
  }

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
