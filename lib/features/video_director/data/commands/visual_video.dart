part of '../project_director_tools.dart';

extension _VisualVideo on _DirectorCommand {
  Future<DirectorToolResult> _createVisualVideo({
    required String script,
    required String brief,
    required DirectorReference reference,
  }) async {
    final production = tools.visualProduction;
    if (production == null) {
      return _failed(
        'Visual scene production is unavailable. No artwork was changed.',
      );
    }
    final audio = tools.recording;
    final identity = await compute(directorVisualProductionIdentity, {
      'script': script,
      'direction': brief,
      'recording': audio?.transcript.fingerprint,
      'reference': reference.png,
      if (tools._profile != null) 'designProfile': tools._profile!.toJson(),
    });
    if (!isActiveVersion()) return _failed('stale_project');
    if (source.scenes.any(
      (scene) => scene.sourceJson[directorVisualProductionKey] == identity,
    )) {
      return _failed('these_scenes_are_already_in_the_project');
    }
    List<DirectorAudioScene>? partitions;
    final result = await production.produce(
      profile: tools._profile,
      model: tools.studio.state.model,
      script: script,
      direction: brief,
      providedMaterial: tools._sourceMaterial,
      reference: reference.png,
      canvas: source.settings.size,
      words: audio?.transcript.words.map((w) => w.text).toList(),
      timings: audio?.transcript.words
          .map((w) => ReferenceWordTiming(w.start, w.end))
          .toList(),
      active: isActiveVersion,
      progress: progress,
      validateNarration: (narration) {
        if (audio != null) {
          partitions = partitionDirectorRecording(audio, narration);
        }
      },
    );
    if (!isActiveVersion()) return _failed('stale_project');
    final count =
        source.scenes.fold<int>(0, (n, s) => n + s.graphics.length) +
        result.scenes.fold<int>(0, (n, s) => n + s.graphics.length);
    if (count > directorMaxElements) {
      return _failed('scene_plan_exceeds_director_context_limit');
    }
    final scenes = <Scene>[];
    final notes = <Map<String, Object?>>[];
    for (var i = 0; i < result.scenes.length; i++) {
      if (!isActiveVersion()) return _failed('stale_project');
      var scene = result.scenes[i].copyWith(
        sourceJson: {
          ...result.scenes[i].sourceJson,
          directorVisualProductionKey: identity,
        },
      );
      if (partitions != null) {
        final part = partitions![i];
        scene = scene.copyWith(
          graphics: [
            for (final graphic in scene.graphics)
              graphic.copyWith(
                duration: WhiteboardSyncPolicy.minDrawingSeconds,
                delay: 0,
              ),
          ],
          audioClips: [part.clip],
          holdDuration: 0,
          transitionOverride: 1,
        );
        progress('Synchronizing drawings with the recording…');
        final synchronized = await tools._synchronized(
          source.copyWith(scenes: [scene]),
          0,
          result.narration[i],
          active,
          transcript: part.transcript,
        );
        final fitted = fitDirectorRecordingScene(
          synchronized.scene,
          part.clip.duration,
          minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
              ? 0
              : .1,
        );
        scene = fitted.scene;
        notes.addAll([
          for (final note in [...synchronized.notes, ...fitted.notes])
            {'sceneId': scene.id, ...note},
        ]);
      }
      scenes.add(scene);
    }
    if (!await _commit(
      source.copyWith(scenes: [...source.scenes, ...scenes]),
      sceneIndex: source.scenes.length,
    )) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'sceneIds': scenes.map((s) => s.id).toList(),
      'synchronizedWithRecording': partitions != null,
      'synchronizationNotes': notes,
      'referenceStyledGraphicIds': [
        for (final s in scenes)
          for (final g in s.graphics) g.id,
      ],
      'artworkRendering': 'Visual studio full-board generation, element separation and shared vector preparation. Lettering inside artwork remains drawn artwork, not native editable text.',
      'productionPipeline': 'referenceStudio',
      'undoSteps': 1,
    });
  }
}
