part of '../project_director_tools.dart';

extension _SceneEdits on _DirectorCommand {
  Future<DirectorToolResult> _editScene() async {
    if (args['move'] != null) {
      return _failed('use_move_layers_for_drawing_order');
    }
    progress('Applying scene edits…');
    if ((tools._editScope != DirectorEditScope.request &&
            args['sceneId'] != tools.editor.state.scene.id) ||
        (tools._editScope == DirectorEditScope.selection &&
            const ['name', 'hold', 'camera'].any(args.containsKey))) {
      return _failed('element_outside_requested_scope');
    }
    for (final value in checkedList(args['edits'] ?? [], directorMaxElements)) {
      final edit = object(value);
      if (!tools._scopeAllows(
        checkedText(args['sceneId'], 100),
        checkedText(edit['graphicId'], 100),
      )) {
        return _failed('element_outside_requested_scope');
      }
    }
    final next = editDirectorScene(source, args);
    return DirectorToolResult({
      'ok': await _commit(next),
      'changed': !identical(next, source),
    });
  }

  Future<DirectorToolResult> _moveLayers() async {
    final id = checkedText(args['sceneId'], 100);
    if (checkedList(
      args['ids'],
      directorMaxElements,
    ).any((value) => !tools._scopeAllows(id, checkedText(value, 100)))) {
      return _failed('element_outside_requested_scope');
    }
    final index = source.scenes.indexWhere((s) => s.id == id);
    if (index < 0) return _failed('unknown_scene');
    final next = editDirectorScene(source, {
      'sceneId': id,
      'move': {
        'ids': args['ids'],
        'placement': args['placement'],
        if (args['reference'] != null) 'reference': args['reference'],
        if (args['position'] != null) 'position': args['position'],
      },
    });
    final prepared = await ProjectPlan.build(next, tools.editor.artworks);
    if (!isActiveVersion()) return _failed('stale_project');
    tools.editor.selectScene(index);
    final result = tools.editor.applyDrawingOrder(
      sceneId: id,
      documentEpoch: tools.editor.documentEpoch,
      sourceOrder: source.scenes[index].graphics.map((g) => g.id).toList(),
      resultOrder: next.scenes[index].graphics.map((g) => g.id).toList(),
    );
    if (result == DrawingOrderCommitResult.applied) {
      tools._preparedPlan = prepared;
    }
    return DirectorToolResult({
      'ok':
          result == DrawingOrderCommitResult.applied ||
          result == DrawingOrderCommitResult.unchanged,
      'changed': result == DrawingOrderCommitResult.applied,
    });
  }

  Future<DirectorToolResult> _reorderScenes() async {
    if (tools._editScope != DirectorEditScope.request) {
      return _failed('scope_does_not_allow_scene_reordering');
    }
    final next = reorderDirectorScenes(source, args);
    return DirectorToolResult({
      'ok': await _commit(
        next,
        sceneIndex: next.scenes.indexWhere(
          (s) => s.id == tools.editor.state.scene.id,
        ),
      ),
      'changed': !identical(next, source),
    });
  }

  Future<DirectorToolResult> _synchronizeScene() async {
    if (tools._editScope == DirectorEditScope.selection ||
        (tools._editScope == DirectorEditScope.scene &&
            args['sceneId'] != tools.editor.state.scene.id)) {
      return _failed('synchronization_requires_whole_requested_scene');
    }
    final id = checkedText(args['sceneId'], 100);
    final index = source.scenes.indexWhere((s) => s.id == id);
    if (index < 0) return _failed('unknown_scene');
    if (source.scenes[index].audioClips.isEmpty) {
      return _failed('scene_recording_required');
    }
    if (!await tools.speech.ready()) {
      return _failed('prepare_speech_model_in_scene_sync');
    }
    progress('Synchronizing drawings with the recording…');
    final synchronized = await tools._synchronized(
      source,
      index,
      checkedText(args['script'] ?? '', directorMaxInput, empty: true),
      active,
    );
    final next = source.copyWith(
      scenes: [...source.scenes]..[index] = synchronized.scene,
    );
    return DirectorToolResult({
      'ok': await _commit(next),
      'synchronizationNotes': synchronized.notes,
    });
  }
}
