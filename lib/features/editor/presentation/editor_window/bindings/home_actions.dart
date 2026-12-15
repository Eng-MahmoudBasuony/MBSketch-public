import '../editor_session.dart';
import 'project_actions.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../../app/di/recent_project_dependencies.dart';
import '../../../../appearance/presentation/appearance/appearance_cubit.dart'
    show AppearancePalette;
import '../../../../home/presentation/home/home_page.dart';
import '../../../../video_annotation/presentation/workspace/native_video_workspace.dart';

final class HomeActions {
  HomeActions(this._window, this._projects);

  final EditorSession _window;
  final ProjectActions _projects;

  static const _files = RecentProjectFiles();
  bool homeOperationRunning = false;
  Future<void> homeOperation(Future<void> Function() action) async {
    if (homeOperationRunning || !_window.mounted) return;
    _window.updateView(() => homeOperationRunning = true);
    try {
      await _window.guarded(action);
    } finally {
      if (_window.mounted) {
        _window.updateView(() => homeOperationRunning = false);
      }
    }
  }

  Widget launch() => HomePage(
    recentProjects: _window.recentProjects,
    onNew: () => homeOperation(_projects.newProject),
    onOpen: () => homeOperation(_projects.openProject),
    onVideo: nativeVideoWorkspaceSupported
        ? () => homeOperation(_projects.openVideoWorkspace)
        : null,
    busy: homeOperationRunning,
    referenceBackground: _window.widget.palette == AppearancePalette.reference,
    resolvePreview: _files.preview,
    previewRevision: (p) =>
        _files.revision(_window.recentProjects.state.paths[p.id]),
    recovery: _window.recovery,
    onRecover: () {
      _window.projectSave.attach();
      _window.editor.load(_window.recovery!);
      _window.updateView(() => _window.launched = true);
    },
    canReveal: _files.canReveal,
    onReveal: _files.reveal,
    onOpenRecent: (p) => homeOperation(() async {
      final project = await _window.store.openRecent(
        p,
        knownContents: _window.projectSave.state.contents,
        shareMediaFrom: _window.editor.state.project,
      );
      if (!_window.mounted) return;
      _window.projectSave.attach(
        path: _window.store.openedPath,
        contents: _window.store.openedContents,
      );
      _window.editor.load(project);
      _window.updateView(() => _window.launched = true);
      if (_window.store.importWarnings.isNotEmpty) {
        _window.message(_window.store.importWarnings.join('\n'));
      }
    }),
  );
}
