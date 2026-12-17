import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart' hide Transition;

import '../../../../app_info/presentation/app_info/app_info_route.dart';
import '../../../../appearance/presentation/language/language_cubit.dart';
import '../../../../automation/presentation/connection_cubit.dart';
import '../../../../automation/presentation/connection_dialog.dart';
import '../../../../design_system/presentation/theme/header_menu_tokens.dart';
import '../../../../drawing_order/presentation/order_editor/drawing_order_cubit.dart';
import '../../../domain/document/editor_cubit.dart';
import '../editor_session.dart';
import '../widgets/editor_edit_menu.dart';
import '../widgets/editor_help_menu.dart';
import '../widgets/editor_language_menu.dart';
import '../widgets/editor_scene_menu.dart';
import '../widgets/editor_tools_menu.dart';
import '../widgets/editor_top_bar.dart';
import '../widgets/editor_view_menu.dart';
import '../widgets/project_file_menu.dart';
import 'artwork_actions.dart';
import 'editor_commands.dart';
import 'playback_actions.dart';
import 'project_actions.dart';
import 'studio_actions.dart';

final class HeaderActions {
  HeaderActions({
    required this._window,
    required this._artwork,
    required this._commands,
    required this._playback,
    required this._projects,
    required this._studio,
  });

  final EditorSession _window;
  final ArtworkActions _artwork;
  final EditorCommands _commands;
  final PlaybackActions _playback;
  final ProjectActions _projects;
  final StudioActions _studio;

  Widget topBar(EditorState s) {
    List<Widget> menus(bool compact, double width) =>
        headerMenus(s, compact: compact, width: width);
    if (!_window.launched) return LauncherTopBar(menuBuilder: menus);
    return BlocBuilder<DrawingOrderCubit, DrawingOrderState>(
      bloc: _window.drawingOrder,
      buildWhen: (before, after) =>
          before.active != after.active || before.canUndo != after.canUndo,
      builder: (_, _) => EditorTopBar(
        title: s.project.title,
        menuBuilder: menus,
        commands: _commands.nativeCommands(s),
        saveState: _window.projectSave.state,
        editingCamera: _window.cameraDraft != null,
      ),
    );
  }

  String _language() => _window.context.read<LanguageCubit>().state.code;
  void _openInfo(bool history) => _window.guarded(
    () => AppInfoRoute.open(
      _window.context,
      destination: history
          ? AppInfoDestination.history
          : AppInfoDestination.about,
    ),
  );
  void _selectTool(String value) {
    switch (value) {
      case 'en':
      case 'ar':
        _window.guarded(
          () => _window.context.read<LanguageCubit>().setLanguage(value),
        );
      case 'studio':
        _window.guarded(_studio.showScriptStudio);
      case 'mcp':
        final connection = _window.connection;
        if (connection != null && _window.launched) {
          _window.guarded(
            () => showEditorConnection(_window.context, connection),
          );
        }
      case 'director':
        _window.guarded(_studio.showVideoDirector);
      case 'snap':
        _window.updateView(() => _window.snap = !_window.snap);
      case 'about':
        _openInfo(false);
      case 'history':
        _openInfo(true);
      case 'project':
        _commands
            .nativeCommands(_window.editor.state)['Project Settings']
            ?.call();
      default:
        _commands
            .nativeCommands(_window.editor.state)[sceneCommands[value]]
            ?.call();
    }
  }

  List<Widget> headerMenus(
    EditorState s, {
    required bool compact,
    required double width,
  }) {
    final connection = _window.connection;
    final dense = width < HeaderMenuTokens.compactBreakpoint;
    bool enabled(String command) =>
        _commands.nativeCommands(s)[command] != null;
    EditorToolsMenu tools([bool? running]) => EditorToolsMenu(
      mcpRunning: running,
      compact: compact,
      onSelected: _selectTool,
      enabled: enabled,
      snapping: () => _window.snap,
      editingCamera: () => _window.cameraDraft != null,
      language: _language,
    );
    return [
      if (!_window.launched)
        EditorLanguageMenu(code: _language, onSelected: _selectTool),
      ProjectFileMenu(
        compact: dense,
        isLaunched: () => _window.launched,
        isSaving: () => _window.projectSave.state.saving,
        canUpdate: () => _window.projectSave.state.canUpdate,
        onSelected: (v) => _window.guarded(() async {
          switch (v) {
            case 'new':
              await _projects.newProject();
            case 'open':
              await _projects.openProject();
            case 'save':
              await _projects.save();
            case 'saveCopy':
              await _projects.save(asCopy: true);
            case 'close':
              if (await _projects.mayClose() && _window.mounted) {
                _playback.stop();
                unawaited(_window.connection?.stop());
                _window.updateView(() => _window.launched = false);
              }
          }
        }),
      ),

      if (_window.launched)
        EditorEditMenu(
          compact: dense,
          onSelected: _artwork.editAction,
          canComplete: () =>
              !s.busy && !_artwork.completingArtwork && s.selection.isNotEmpty,
        ),
      EditorViewMenu(
        compact: dense,
        themeMode: _window.widget.themeMode,
        palette: _window.widget.palette,
        onTheme: _window.widget.onTheme,
        onPalette: _window.widget.onPalette,
        soundEnabled: () => _window.intro.state.soundEnabled,
        onToggleSound: () => unawaited(
          _window.intro.setSoundEnabled(!_window.intro.state.soundEnabled),
        ),
      ),
      if (_window.launched && !compact)
        EditorSceneMenu(enabled: enabled, onSelected: _selectTool),
      if (_window.launched)
        if (connection == null)
          tools()
        else
          BlocBuilder<ConnectionCubit, ConnectionPhase>(
            bloc: connection,
            builder: (_, phase) => tools(phase == ConnectionPhase.running),
          ),
      if (!_window.launched || !compact)
        EditorHelpMenu(
          compact: !_window.launched || compact,
          onSelected: _openInfo,
        ),
    ];
  }
}
