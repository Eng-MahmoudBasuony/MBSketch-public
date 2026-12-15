part of '../director_automatic_production.dart';

extension _AssembleVisits on _ProductionAttempt {
  Future<List<Scene>> _assembleVisits(
    DirectorStoryPlan story,
    Map<String, Scene> boardScenes,
    String narrationGroup,
    List<Map<String, Object?>> notes,
  ) async {
    final visited = <String>{};
    final scenes = <Scene>[];
    final boardTopics = {for (final b in story.boards) b.key: b.topic};
    for (var i = 0; i < story.scenes.length; i++) {
      check();
      final visit = story.scenes[i], audio = story.audio[i];
      final board = boardScenes[visit.board]!;
      final returning = !visited.add(visit.board);
      final nativeBoard = board.sourceJson[technicalBoardKey] is Map;
      final groups = <String, String>{};
      final graphicIds = {for (final g in board.graphics) g.id: newId()};
      var scene = Scene(
        name: board.name,
        audioClips: audio.clips,
        transitionOverride: 1,
        holdDuration: 0,
        graphics: [
          for (final g in board.graphics)
            g.copyWith(
              id: graphicIds[g.id],
              sourceJson: remapDirectorExampleQualification(
                g,
                graphicIds,
                remapGraphicConnections(g, graphicIds),
              ),
              groupId: g.groupId == null
                  ? null
                  : groups.putIfAbsent(g.groupId!, newId),
              duration:
                  returning ||
                      isDirectorExampleQualification(g) ||
                      (nativeBoard && g.duration == 0)
                  ? 0
                  : WhiteboardSyncPolicy.minDrawingSeconds,
              delay: 0,
            ),
        ],
        sourceJson: {
          ...board.sourceJson,
          sceneNarrationGroupKey: narrationGroup,
          directorStoryKey: {
            'identity': identity,
            'backup': backup,
            'board': visit.board,
            'topic': boardTopics[visit.board],
            'returning': returning,
            'focus': visit.focus,
            'firstWord': visit.first,
            'lastWord': visit.last,
            'duration': audio.duration,
            'sources': track.sources,
            'corrections': story.corrections,
            'originalWords': track.words
                .sublist(visit.first, visit.last + 1)
                .map((w) => w.text)
                .toList(),
          },
        },
      );
      progress('Synchronizing drawings with the recording…');
      final synced = await synchronize(scene, audio);
      check();
      await spending?.synchronizedVisit();
      final fitted = fitDirectorRecordingScene(
        synced.scene,
        audio.duration,
        minEntranceSeconds: source.settings.entrance == Entrance.handDrawn
            ? 0
            : .1,
      );
      scene = fitted.scene;
      validateDirectorExampleQualifications(scene);
      notes.addAll([...synced.notes, ...fitted.notes]);
      progress('Reviewing attention without unnecessary camera movement…');
      final reviewed = await attention.review(
        source: source,
        scene: scene,
        transcript: audio.transcript,
        model: model,
        intact: false,
        returning: returning,
        active: active,
        direction: direction,
      );
      check();
      scene = reviewed.scene;
      validateDirectorExampleQualifications(scene);
      await verifyDirectorExampleQualificationTiming(
        scene: scene,
        settings: source.settings,
        art: integrity.art,
        active: active,
      );
      check();
      notes.add(reviewed.note);
      scenes.add(scene);
      if (scenes.fold<int>(0, (n, s) => n + s.graphics.length) >
          directorMaxElements) {
        throw const FormatException('Too many generated elements.');
      }
    }
    return scenes;
  }
}
