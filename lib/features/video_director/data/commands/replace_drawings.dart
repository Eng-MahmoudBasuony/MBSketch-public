part of '../project_director_tools.dart';

extension _ReplaceDrawings on _DirectorCommand {
  Future<DirectorToolResult> _replaceProjectDrawings({
    required List<DirectorProjectNarration> narration,
    required String brief,
    required DirectorReference? reference,
    required DirectorArtworkMode? artworkMode,
  }) async {
    if (tools._audio.version == null ||
        !tools.isCurrent(tools._audio.version!) ||
        tools._audio.plan == null ||
        !identical(tools._audio.plan!.project, source)) {
      return _failed(directorProjectAudioChanged);
    }
    // Replacing artwork is explicit, but the established locked/hidden policy
    // still applies. Reject the entire batch before consuming image requests.
    if (narration.any(
      (n) => n.source.scene.graphics.any((g) => g.locked || !g.visible),
    )) {
      return _failed(
        'Selected scenes contain locked or hidden drawings. Unlock or show them before replacing the drawings.',
      );
    }
    final useReference =
        reference != null && artworkMode != DirectorArtworkMode.vector;
    if (artworkMode == DirectorArtworkMode.referenceImage &&
        reference == null) {
      return _failed(
        'Attach a style reference before generating project scenes in reference-image mode.',
      );
    }
    if (useReference && tools.visualProduction == null) {
      return _failed(
        'Visual scene production is unavailable. No artwork was changed.',
      );
    }
    final replacements = <String, Scene>{};
    final notes = <Map<String, Object?>>[];
    for (final input in narration) {
      if (!isActiveVersion()) return _failed('stale_project');
      final original = input.source.scene;
      final transcript = input.transcript;
      final identity = await compute(directorVisualProductionIdentity, {
        'script': input.text,
        'direction': brief,
        'recording': transcript.fingerprint,
        'reference': useReference ? reference.png : Uint8List(0),
        if (tools._profile != null) 'designProfile': tools._profile!.toJson(),
      });
      if (!isActiveVersion()) return _failed('stale_project');
      if (original.sourceJson[directorVisualProductionKey] == identity) {
        return _failed('these_scenes_are_already_in_the_project');
      }
      late Scene generated;
      if (useReference) {
        final result = await tools.visualProduction!.produce(
          profile: tools._profile,
          model: tools.studio.state.model,
          script: input.text,
          direction: brief,
          reference: reference.png,
          canvas: source.settings.size,
          sceneCount: 1,
          words: transcript.words.map((w) => w.text).toList(),
          timings: transcript.words
              .map((w) => ReferenceWordTiming(w.start, w.end))
              .toList(),
          active: isActiveVersion,
          progress: progress,
          validateNarration: (parts) {
            if (parts.length != 1 ||
                searchText(parts.single) != searchText(input.text)) {
              throw const FormatException(
                'Narration does not match the recording',
              );
            }
          },
        );
        generated = result.scenes.single;
      } else {
        // Existing scene boundaries are user-owned. This path uses Script
        // Studio's normal planner/generator, with a checked single-board plan.
        await tools._prepareStudioProfile();
        if (!isActiveVersion()) return _failed('stale_project');
        await tools.studio.plan(input.text, brief, sceneCount: 1);
        if (!isActiveVersion()) return _failed('stale_project');
        final doc = tools.studio.state.document;
        if (doc.script != input.text ||
            doc.brief != brief ||
            doc.scenes.length != 1 ||
            searchText(doc.scenes.single.narration) != searchText(input.text)) {
          return _failed(
            'Project narration needs one complete board per selected scene. No scenes were changed.',
          );
        }
        tools.studio.select(0);
        await tools.studio.generateScene();
        final ready = tools.studio.state.document;
        if (!ready.ready(ready.scenes.single)) {
          return _failed('drawing_generation_failed');
        }
        generated = ready.buildScene(ready.scenes.single, source.settings.size);
      }
      if (!isActiveVersion()) return _failed('stale_project');
      // Retain the actual source scene identity, audio placements and cameras.
      // Only drawings and their synchronization metadata are replaced.
      var scene = original.copyWith(
        graphics: [
          for (final g in generated.graphics)
            g.copyWith(
              duration: WhiteboardSyncPolicy.minDrawingSeconds,
              delay: 0,
            ),
        ],
        audioClips: input.source.clips,
        holdDuration: 0,
        sourceJson: {
          for (final entry in original.sourceJson.entries)
            if (entry.key != sceneSyncKey) entry.key: entry.value,
          ...generated.sourceJson,
          directorVisualProductionKey: identity,
        },
      );
      progress('Synchronizing drawings with the recording…');
      final synchronized = await tools._synchronized(
        source.copyWith(scenes: [scene]),
        0,
        input.text,
        active,
        transcript: transcript,
        transcriptsByClip: {
          for (var i = 0; i < input.source.clips.length; i++)
            input.source.clips[i].id: input.transcripts[i],
        },
      );
      final fitted = fitDirectorRecordingScene(
        synchronized.scene,
        input.source.duration,
        minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
            ? 0
            : .1,
      );
      scene = fitted.scene.copyWith(audioClips: original.audioClips);
      replacements[original.id] = scene;
      notes.addAll([
        for (final note in [...synchronized.notes, ...fitted.notes])
          {'sceneId': original.id, ...note},
      ]);
    }
    final next = source.copyWith(
      scenes: [
        for (final scene in source.scenes) replacements[scene.id] ?? scene,
      ],
    );
    if (next.scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
        directorMaxElements) {
      return _failed('scene_plan_exceeds_director_context_limit');
    }
    if (!await _commit(
      next,
      preserveTimeline: tools._audio.plan,
      sceneIndex: source.scenes.indexWhere(
        (s) => replacements.containsKey(s.id),
      ),
    )) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'operation': 'replaced_project_scene_drawings',
      'sceneIds': replacements.keys.toList(),
      'synchronizedWithRecording': true,
      'synchronizationNotes': notes,
      'productionPipeline': useReference ? 'referenceStudio' : 'scriptStudio',
      'referenceStyledGraphicIds': useReference
          ? [
              for (final scene in replacements.values)
                for (final g in scene.graphics) g.id,
            ]
          : <String>[],
      'preservedAudioAndTimeline': true,
      'undoSteps': 1,
    });
  }
}
