part of '../project_director_tools.dart';

extension _ArtworkEdits on _DirectorCommand {
  Future<DirectorToolResult> _reviseElements() async {
    final sceneId = checkedText(args['sceneId'], 100);
    final index = source.scenes.indexWhere((s) => s.id == sceneId);
    if (index < 0) return _failed('unknown_scene');
    final ids = checkedList(
      args['ids'],
      directorRevisionLimit,
    ).map((v) => checkedText(v, 100)).toList();
    if (ids.isEmpty || ids.toSet().length != ids.length) {
      return _failed('invalid_revision_scope');
    }
    final instruction = checkedText(args['instruction'], 2000);
    final scene = source.scenes[index];
    final byId = {for (final g in scene.graphics) g.id: g};
    if (byId.length != scene.graphics.length) {
      return _failed('duplicate_elements');
    }
    final revision =
        tools.artworkRevision ??
        DirectorArtworkRevision(tools.studio.ai, tools.editor.artworks);
    final nativeEdits = checkedList(
      args['edits'] ?? [],
      directorMaxElements,
    ).map(object).toList();
    // Validate the complete batch before inference. It cannot partially
    // overwrite a saved project when a later target is invalid/protected.
    for (final id in ids) {
      final g = byId[id];
      if (g == null || !tools._scopeAllows(sceneId, id)) {
        return _failed('element_outside_requested_scope');
      }
      final issue = directorArtworkRevisionIssue(g);
      if (issue != null) return _failed(issue);
    }
    for (final edit in nativeEdits) {
      final native = byId[checkedText(edit['graphicId'], 100)];
      if (native == null ||
          (native.text == null &&
              native.sourceJson['FlutterConnection'] is! Map) ||
          !const [
            'color',
            'bold',
            'italic',
            'fontSize',
            'text',
          ].contains(edit['property'])) {
        return _failed('invalid_native_revision');
      }
      if (!tools._scopeAllows(sceneId, checkedText(edit['graphicId'], 100))) {
        return _failed('element_outside_requested_scope');
      }
    }
    final validated = editDirectorScene(source, {
      'sceneId': sceneId,
      'edits': nativeEdits,
    });
    final graphics = [...validated.scenes[index].graphics];
    final style = tools._styleReference;
    final artworkMode = tools._artworkMode(args);
    progress(
      style != null && artworkMode != DirectorArtworkMode.vector
          ? 'Generating reference-style artwork. This may take several minutes; you can stop.'
          : 'Revising the requested artwork…',
    );
    for (final id in ids) {
      if (!isActiveVersion()) {
        return _failed('stale_project');
      }
      final at = graphics.indexWhere((g) => g.id == id);
      graphics[at] = await revision.revise(
        graphics[at],
        instruction: instruction,
        model: tools.studio.state.model,
        effort: tools.studio.state.effort,
        style: tools.studio.state.document.drawingStyle,
        reference: style,
        profile: tools._profile,
        mode: artworkMode,
        entrance: source.settings.entrance,
        active: isActiveVersion,
      );
      if (!isActiveVersion()) {
        return _failed('stale_project');
      }
    }
    final next = validated.copyWith(
      scenes: [...validated.scenes]
        ..[index] = validated.scenes[index].copyWith(graphics: graphics),
    );
    if (jsonEncode(next.toJson()) == jsonEncode(source.toJson())) {
      return const DirectorToolResult({
        'ok': true,
        'changed': false,
        'undoSteps': 0,
      });
    }
    return DirectorToolResult({
      'ok': await _commit(next),
      'graphicIds': ids,
      'undoSteps': 1,
    });
  }

  Future<DirectorToolResult> _redrawElement() async {
    final sceneId = checkedText(args['sceneId'], 100);
    final graphicId = checkedText(args['graphicId'], 100);
    if (!tools._scopeAllows(sceneId, graphicId)) {
      return _failed('element_outside_requested_scope');
    }
    final instruction = checkedText(args['instruction'], 1000);
    final index = source.scenes.indexWhere((s) => s.id == sceneId);
    if (index < 0) return _failed('unknown_scene');
    final scene = source.scenes[index];
    final at = scene.graphics.indexWhere((g) => g.id == graphicId);
    if (at < 0) return _failed('unknown_element');
    final graphic = scene.graphics[at];
    if (graphic.locked ||
        !graphic.visible ||
        graphic.svg == null ||
        rasterArtwork(graphic) != null ||
        graphic.text != null) {
      return _failed('protected_or_non_vector_element');
    }
    final assetId = graphic.sourceJson['StudioAssetId'];
    final drafts = tools.studio.state.document.scenes;
    final draftIndex = drafts.indexWhere(
      (s) => s.elements.any((e) => !e.isText && e.assetId == assetId),
    );
    if (assetId is! String || assetId.isEmpty || draftIndex < 0) {
      return _failed('drawing_is_not_in_the_current_director_draft');
    }
    final originalAsset = tools.studio.state.document.assets[assetId];
    if (originalAsset == null || graphic.svg != originalAsset.svg) {
      return _failed('drawing_has_manual_changes_outside_the_director_draft');
    }
    final elementIndex = drafts[draftIndex].elements.indexWhere(
      (e) => !e.isText && e.assetId == assetId,
    );
    tools.studio.select(draftIndex);
    progress('Revising the selected drawing…');
    await tools.studio.redrawElement(elementIndex, instruction);
    if (!isActiveVersion()) return _failed('stale_project');
    final revised =
        tools.studio.state.document.scenes[draftIndex].elements[elementIndex];
    final asset = tools.studio.state.document.assetFor(revised);
    if (asset == null || asset.id == assetId) {
      return _failed('drawing_revision_failed_or_unchanged');
    }
    final replacement = graphic.copyWith(
      svg: asset.svg,
      sourceJson: {...graphic.sourceJson, 'StudioAssetId': asset.id},
    );
    final next = source.copyWith(
      scenes: [...source.scenes]
        ..[index] = scene.copyWith(
          graphics: [...scene.graphics]..[at] = replacement,
        ),
    );
    return DirectorToolResult({
      'ok': await _commit(next),
      'graphicId': graphic.id,
    });
  }
}
