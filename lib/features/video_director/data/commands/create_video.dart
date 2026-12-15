part of '../project_director_tools.dart';

extension _CreateVideo on _DirectorCommand {
  Future<DirectorToolResult> _createVideo() async {
    progress('Planning complete scenes…');
    final reference = tools._styleReference;
    final artworkMode = tools._artworkMode(args);
    final referenceImages =
        artworkMode == DirectorArtworkMode.referenceImage ||
        (reference != null && artworkMode != DirectorArtworkMode.vector);
    final revision = tools.artworkRevision;
    if (referenceImages &&
        reference == null &&
        (revision?.images == null || !await revision!.images!.available())) {
      return _failed(
        'Reference-style image generation is unavailable. No artwork was changed. Choose vector artwork explicitly or retry with image generation available.',
      );
    }
    final script = checkedText(args['script'], directorMaxInput, empty: true);
    final brief = checkedText(args['brief'], 2000, empty: true);
    final projectNarration = tools._audio.narration;
    final effective = projectNarration.isNotEmpty
        ? projectNarration.map((n) => n.text).join(' ')
        : tools.recording?.text ?? script;
    if (effective.trim().isEmpty) {
      return _failed('script_or_recording_required');
    }
    // Recording is the timing/content authority. A differing script may
    // be used only after the user has corrected/replaced the recording.
    if ((tools.recording != null || projectNarration.isNotEmpty) &&
        script.isNotEmpty &&
        searchText(script) != searchText(effective)) {
      return _failed('script_does_not_match_recording');
    }
    if (projectNarration.isNotEmpty) {
      return await _replaceProjectDrawings(
        narration: projectNarration,
        brief: brief,
        reference: reference,
        artworkMode: artworkMode,
      );
    }
    if (reference != null && artworkMode != DirectorArtworkMode.vector) {
      return await _createVisualVideo(
        script: effective,
        brief: brief,
        reference: reference,
      );
    }
    if (!isActiveVersion()) return _failed('stale_project');
    await tools._prepareStudioProfile();
    if (!isActiveVersion()) return _failed('stale_project');
    await tools.studio.plan(effective, brief);
    if (!isActiveVersion()) return _failed('stale_project');
    if (tools.studio.state.document.script != effective ||
        tools.studio.state.document.scenes.isEmpty ||
        tools.studio.state.document.brief != brief) {
      return _failed('scene_planning_failed');
    }
    final doc = tools.studio.state.document;
    if (referenceImages &&
        doc.scenes.fold<int>(
              0,
              (n, s) => n + s.elements.where((e) => !e.isText).length,
            ) >
            directorRevisionLimit) {
      return _failed('reference_artwork_batch_exceeds_limit');
    }
    final resultingElements =
        source.scenes.fold<int>(0, (n, s) => n + s.graphics.length) +
        doc.scenes.fold<int>(
          0,
          (n, s) => n + s.elements.length + s.links.length,
        );
    if (resultingElements > directorMaxElements) {
      return _failed('scene_plan_exceeds_director_context_limit');
    }
    if (doc.scenes.any((s) => source.scenes.any((old) => old.id == s.id))) {
      return _failed('these_scenes_are_already_in_the_project');
    }
    // Validate speech partitioning before consuming drawing requests.
    final parts = tools.recording == null
        ? null
        : partitionDirectorRecording(
            tools.recording!,
            doc.scenes.map((s) => s.narration).toList(),
          );
    final scenes = <Scene>[];
    final synchronizationNotes = <Map<String, Object?>>[];
    final referenceStyledIds = <String>[];
    for (var i = 0; i < doc.scenes.length; i++) {
      if (!isActiveVersion()) {
        return _failed('stale_project');
      }
      progress('Generating scene drawings…');
      tools.studio.select(i);
      await tools.studio.generateScene();
      if (!isActiveVersion()) {
        return _failed('stale_project');
      }
      final current = tools.studio.state.document;
      if (!current.ready(current.scenes[i])) {
        return _failed('drawing_generation_failed');
      }
      var scene = current.buildScene(current.scenes[i], source.settings.size);
      if (referenceImages) {
        progress(
          'Generating reference-style artwork. This may take several minutes; you can stop.',
        );
        final graphics = <Graphic>[];
        for (final graphic in scene.graphics) {
          if (!isActiveVersion()) {
            return _failed('stale_project');
          }
          if (graphic.text != null ||
              graphic.sourceJson['FlutterConnection'] is Map) {
            graphics.add(graphic);
            continue;
          }
          graphics.add(
            await revision!.revise(
              graphic,
              instruction: brief,
              model: tools.studio.state.model,
              effort: tools.studio.state.effort,
              style: current.drawingStyle,
              reference: reference,
              profile: tools._profile,
              mode: artworkMode,
              entrance: source.settings.entrance,
              active: isActiveVersion,
            ),
          );
          referenceStyledIds.add(graphic.id);
        }
        scene = scene.copyWith(graphics: graphics);
      }
      if (parts != null) {
        // New, uncommitted artwork has no manual timing to retain. Seed
        // a minimal drawing lane so the shared scheduler derives timing
        // from speech. Zero-duration artwork at zero is intentionally
        // treated as already present by the existing sync policy.
        scene = scene.copyWith(
          graphics: [
            for (final g in scene.graphics)
              g.copyWith(
                duration: WhiteboardSyncPolicy.minDrawingSeconds,
                delay: 0,
              ),
          ],
          audioClips: [parts[i].clip],
          holdDuration: 0,
          transitionOverride: 1,
        );
        progress('Synchronizing drawings with the recording…');
        final synchronized = await tools._synchronized(
          source.copyWith(scenes: [scene]),
          0,
          current.scenes[i].narration,
          active,
          transcript: parts[i].transcript,
        );
        final fitted = fitDirectorRecordingScene(
          synchronized.scene,
          parts[i].clip.duration,
          minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
              ? 0
              : .1,
        );
        scene = fitted.scene;
        synchronizationNotes.addAll([
          for (final note in [...synchronized.notes, ...fitted.notes])
            {'sceneId': scene.id, ...note},
        ]);
      }
      scenes.add(scene);
    }
    final next = source.copyWith(scenes: [...source.scenes, ...scenes]);
    if (!await _commit(next, sceneIndex: source.scenes.length)) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'sceneIds': scenes.map((s) => s.id).toList(),
      'synchronizedWithRecording': parts != null,
      'synchronizationNotes': synchronizationNotes,
      'referenceStyledGraphicIds': referenceStyledIds,
      if (referenceImages) 'artworkRendering': 'Per-subject reference images retain texture; native text/connectors stay editable. Images use the existing raster reveal, not synthetic pen strokes.',
      'undoSteps': 1,
    });
  }
}
