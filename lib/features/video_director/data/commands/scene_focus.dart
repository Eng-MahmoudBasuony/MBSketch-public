part of '../project_director_tools.dart';

extension _SceneFocus on _DirectorCommand {
  Future<DirectorToolResult> _inspectFrame() async {
    progress('Rendering a review frame…');
    final plan = await ProjectPlan.build(source, tools.editor.artworks);
    final time = checkedNumber(args['time'], 0, plan.duration);
    final image = await DoodleRenderer(tools.editor.artworks).frame(
      plan,
      time,
      scale: directorReviewEdge / source.settings.size.longestSide,
    );
    try {
      final bytes = await image.toByteData(format: ImageByteFormat.png);
      if (!isActiveVersion()) {
        return _failed('stale_project');
      }
      final segment = plan.segments
          .where((s) => time >= s.contentStart && time <= s.end)
          .lastOrNull;
      if (segment != null) {
        tools._focusFrame = (version: version, sceneId: segment.plan.scene.id);
      }
      return DirectorToolResult(
        {'ok': true, 'time': time, 'duration': plan.duration},
        image: bytes!.buffer.asUint8List(
          bytes.offsetInBytes,
          bytes.lengthInBytes,
        ),
      );
    } finally {
      image.dispose();
    }
  }

  Future<DirectorToolResult> _inspectSceneTiming() async {
    final id = checkedText(args['sceneId'], 100);
    if (!source.scenes.any((s) => s.id == id)) {
      return _failed('unknown_scene');
    }
    final page = args['firstWord'] ?? 0;
    if (page is! int || page < 0) {
      return _failed('Invalid camera focus request.');
    }
    var reading = tools._focusReading;
    if (reading == null ||
        !tools.isCurrent(reading.version) ||
        reading.narration.source.scene.id != id) {
      if (!await tools.speech.ready()) {
        return _failed('prepare_speech_model_in_scene_sync');
      }
      progress('Reading current scene speech…');
      final choices = await tools.projectAudio(active);
      final choice = choices.where((s) => s.scene.id == id).firstOrNull;
      if (choice == null) return _failed('scene_recording_required');
      final transcripts = <SpeechTranscript>[];
      for (final clip in choice.clips) {
        transcripts.add(await tools.speech.analyze(clip, language: 'auto'));
        if (!isActiveVersion()) {
          return _failed('stale_project');
        }
      }
      reading = (
        id: newId(),
        version: version,
        narration: DirectorProjectNarration(choice, transcripts),
      );
      tools._focusReading = reading;
    }
    final words = reading.narration.transcript.words;
    if (page >= words.length) {
      return _failed('Invalid camera focus request.');
    }
    final end = math.min(words.length, page + directorSpeechPageWords);
    return DirectorToolResult({
      'ok': true,
      'inspectionId': reading.id,
      'sceneId': id,
      'start': reading.narration.source.start,
      'duration': reading.narration.source.duration,
      'totalWords': words.length,
      'nextWord': end < words.length ? end : null,
      'words': [
        for (var i = page; i < end; i++) {'index': i, ...words[i].toJson()},
      ],
      'focus': source.scenes
          .firstWhere((s) => s.id == id)
          .sourceJson[directorFocusKey],
    });
  }

  Future<DirectorToolResult> _focusScene() async {
    final id = checkedText(args['sceneId'], 100);
    if (tools._editScope == DirectorEditScope.selection ||
        (tools._editScope == DirectorEditScope.scene &&
            id != tools.editor.state.scene.id)) {
      return _failed('synchronization_requires_whole_requested_scene');
    }
    final index = source.scenes.indexWhere((s) => s.id == id);
    if (index < 0) return _failed('unknown_scene');
    final reading = tools._focusReading;
    if (args['operation'] != 'clear' &&
        (reading == null ||
            reading.id != args['inspectionId'] ||
            !tools.isCurrent(reading.version) ||
            reading.narration.source.scene.id != id ||
            tools._focusFrame?.sceneId != id ||
            !tools.isCurrent(tools._focusFrame!.version))) {
      return _failed('Read current scene speech before focusing the camera.');
    }
    final plan = identical(tools.editor.state.plan?.project, source)
        ? tools.editor.state.plan!
        : await ProjectPlan.build(source, tools.editor.artworks);
    if (!isActiveVersion()) return _failed('stale_project');
    final candidate = focusDirectorScene(
      scene: source.scenes[index],
      canvas: tools._canvas,
      duration: plan.segments[index].plan.duration,
      availability: {
        for (final g in plan.segments[index].plan.graphics)
          g.graphic.id: (
            revealStart: g.start,
            revealedAt: g.start + g.duration,
            visibleUntil: g.exit?.start ?? plan.segments[index].plan.duration,
          ),
      },
      args: args,
      transcript: args['operation'] == 'clear'
          ? null
          : reading!.narration.transcript,
    );
    final changed = !identical(candidate, source.scenes[index]);
    final next = changed
        ? source.copyWith(scenes: [...source.scenes]..[index] = candidate)
        : source;
    return DirectorToolResult({
      'ok': await _commit(next, preserveTimeline: plan),
      'changed': changed,
      'focus': candidate.sourceJson[directorFocusKey],
    });
  }
}
