part of '../project_director_tools.dart';

extension _DirectVideo on _DirectorCommand {
  Future<DirectorToolResult> _directVideo(String brief) async {
    final production = tools.visualProduction,
        reference = tools._styleReference,
        store = tools.backups;
    if (production == null || reference == null || store == null) {
      return _failed(
        'Automatic direction needs audio, a style reference and original-project backup support.',
      );
    }
    final selected = tools._audio.narration;
    if (selected.isEmpty && tools.recording == null) {
      return _failed('Attach narration before automatic direction.');
    }
    var first = source.scenes.length, last = first - 1;
    var removedEmptySceneIds = const <String>[];
    var replacedSilentSceneIds = const <String>[];
    if (selected.isNotEmpty) {
      if (tools._audio.version == null ||
          !tools.isCurrent(tools._audio.version!)) {
        return _failed(directorProjectAudioChanged);
      }
      final scope = DirectorAutomaticScope(
        source,
        selected.map((n) => n.source.scene.id).toSet(),
      );
      first = scope.first;
      last = scope.last;
      removedEmptySceneIds = scope.removedEmptySceneIds;
      replacedSilentSceneIds = scope.replacedSilentSceneIds;
    }

    progress('Saving the original project before automatic direction…');
    final backup = await store.write(source);
    tools._automaticBackup = backup;
    if (!isActiveVersion()) return _failed('stale_project');
    final narration = <DirectorProjectNarration>[];
    if (selected.isEmpty) {
      final r = tools.recording!;
      narration.add(
        DirectorProjectNarration(
          DirectorProjectAudioScene(
            scene: Scene(),
            start: 0,
            duration: r.clip.duration,
            clips: [r.clip],
          ),
          [r.transcript],
        ),
      );
    } else {
      // Automatic reflow deliberately reads each complete original trim, rather
      // than truncating it to obsolete drawing/camera boundaries as create_video
      // must do. Keep clip order and internal silence; discard placement gaps.
      for (final input in selected) {
        final clips = <SceneAudioClip>[];
        final transcripts = <SpeechTranscript>[];
        final originals = [...input.source.scene.audioClips]
          ..sort((a, b) => a.start.compareTo(b.start));
        for (final original in originals) {
          if (original.clip.volume == 0) continue;
          final duration = original.sourceDuration > 0
              ? original.sourceDuration
              : (await tools.waveforms.load(original.clip.data)).duration;
          if (!isActiveVersion()) return _failed('stale_project');
          final clip = SceneAudioClip(
            id: original.id,
            clip: original.clip,
            start: original.start,
            sourceDuration: duration,
          );
          if (!clip.duration.isFinite || clip.duration <= 0) {
            throw const FormatException('Invalid audio timing.');
          }
          clips.add(clip);
          final cached = input.source.clips.indexWhere(
            (c) =>
                c.id == clip.id &&
                c.start == clip.start &&
                c.clip.trimStart == clip.clip.trimStart &&
                c.duration == clip.duration,
          );
          transcripts.add(
            cached >= 0
                ? input.transcripts[cached]
                : await tools.speech.analyze(clip, language: 'auto'),
          );
          if (!isActiveVersion()) return _failed('stale_project');
        }
        narration.add(
          DirectorProjectNarration(
            DirectorProjectAudioScene(
              scene: input.source.scene,
              start: input.source.start,
              duration: input.source.duration,
              clips: clips,
            ),
            transcripts,
          ),
        );
      }
    }
    final track = DirectorNarrationTrack(narration);
    final identity = await compute(directorVisualProductionIdentity, {
      'script': track.text,
      'direction': brief,
      'recording': jsonEncode(
        narration.map((n) => n.transcript.fingerprint).toList(),
      ),
      'reference': reference.png,
      if (tools._profile != null) 'designProfile': tools._profile!.toJson(),
    });
    if (!isActiveVersion()) return _failed('stale_project');
    if (source.scenes.any(
      (s) =>
          s.sourceJson[directorStoryKey] is Map &&
          (s.sourceJson[directorStoryKey] as Map)['identity'] == identity,
    )) {
      return _failed('these_scenes_are_already_in_the_project');
    }
    final result =
        await DirectorAutomaticProduction(
          DirectorStoryPlanner(tools.studio.ai),
          production,
          DirectorBoardIntegrity(tools.editor.artworks, production.vectorizer),
          DirectorAttentionReview(tools.studio.ai, tools.editor.artworks),
        ).run(
          source: source,
          track: track,
          reference: reference,
          profile: tools._profile,
          direction: brief,
          model: tools.studio.state.model,
          providedSourceMaterial: tools._sourceMaterial,
          effort: tools.studio.state.effort,
          backup: backup,
          identity: identity,
          preparations: tools.preparations,
          spending: tools.spending,
          active: isActiveVersion,
          progress: progress,
          synchronize: (scene, audio) => tools._synchronized(
            source.copyWith(scenes: [scene]),
            0,
            audio.transcript.words.map((w) => w.text).join(' '),
            isActiveVersion,
            transcript: audio.transcript,
            transcriptsByClip: audio.byClip,
          ),
        );
    final generated = [...result.scenes];
    if (selected.isNotEmpty) {
      generated[generated.length - 1] = generated.last.copyWith(
        transitionOverride: source.scenes[last].transitionOverride,
      );
    }
    final next = source.copyWith(
      scenes: [
        ...source.scenes.take(first),
        ...generated,
        ...source.scenes.skip(last + 1),
      ],
    );
    if (next.scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
        directorMaxElements) {
      throw const FormatException('Too many generated elements.');
    }
    if (!await _commit(
      next,
      sceneIndex: first,
      sceneDurations: {
        for (final scene in generated)
          scene.id:
              (scene.sourceJson[directorStoryKey] as Map)['duration'] as double,
      },
    )) {
      return _failed('stale_project');
    }
    return DirectorToolResult({
      'ok': true,
      'backup': backup,
      'productionPipeline': 'reference-studio-automatic-storyboard',
      'sceneIds': generated.map((s) => s.id).toList(),
      'recordingDuration': track.duration,
      'timelineRebuilt': true,
      'reusedReviewedStoryboard': result.reusedStoryboard,
      'reusedReviewedBoardIds': result.reusedBoardIds.toList(),
      'reusedPendingBoardIds': result.reusedPendingBoardIds.toList(),
      'removedEmptySceneIds': removedEmptySceneIds,
      'replacedSilentSceneIds': replacedSilentSceneIds,
      'synchronizationNotes': result.notes,
      'returningBoardsAppearIntact': true,
      'sourceAudioPreserved': true,
    });
  }
}
