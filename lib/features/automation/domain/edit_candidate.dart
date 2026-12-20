part of 'editor_edits.dart';

final class _EditCandidate {
  _EditCandidate(this.project, this.label, this.details, this.time);
  final DoodleProject project;
  final String label;
  final Map<String, dynamic> details;
  final double time;

  static Future<_EditCandidate> prepare(
    EditorCubit editor,
    EditorContext source,
    ProjectPlan plan,
    String tool,
    String graphicId,
    double? seconds,
    Map<String, dynamic> args,
    bool Function() current,
    NarrationServices? narration,
  ) async {
    if (tool == 'create_video') {
      return _createVideo(editor, source, args, current);
    }
    if (tool == 'set_graphic_duration' &&
        (seconds == null ||
            !seconds.isFinite ||
            seconds < .05 ||
            seconds > 60)) {
      throw const EditFailure('INVALID_DURATION');
    }
    final index = editor.state.sceneIndex;
    final scene = source.project.scenes[index];
    if (tool == 'sync_scene_narration') {
      return _syncScene(editor, source, plan, index, args, current, narration);
    }
    final graphics = [...scene.graphics];
    final matches = graphics.indexed
        .where((e) => e.$2.id == graphicId)
        .toList();
    if (matches.length != 1 ||
        (source.selection.isNotEmpty &&
            (source.selection.length != 1 ||
                !source.selection.contains(graphicId)))) {
      throw const EditFailure('INVALID_TARGET');
    }
    final (i, graphic) = matches.single;
    if (graphic.locked ||
        !graphic.visible ||
        graphic.groupId != null ||
        graphic.isGeneratedSpeechEmphasis) {
      throw const EditFailure('PROTECTED_LAYER');
    }
    final segment = plan.segments[index];
    final layer =
        segment.plan.graphics[graphics.take(i).where((g) => g.visible).length];
    if (tool == 'trace_image') {
      return _traceEdit(
        editor,
        source,
        segment.contentStart,
        layer,
        index,
        i,
        args,
        current,
        narration,
      );
    }
    final change = tool == 'set_graphic_duration'
        ? null
        : tool == 'auto_time_drawing'
        ? timeDrawing(graphic, layer.artwork, source.project.settings)
        : DrawingStyle(layer, source.project.settings).change(tool, args);
    if (change == null
        ? graphic.duration == seconds
        : identical(change.graphic, graphic) &&
              identical(change.settings, source.project.settings)) {
      return _EditCandidate(source.project, '', {}, 0);
    }
    graphics[i] = change?.graphic ?? graphic.copyWith(duration: seconds);
    final scenes = [...source.project.scenes]
      ..[index] = scene.copyWith(graphics: graphics);
    return _EditCandidate(
      source.project.copyWith(
        scenes: tool == "set_hand_style" ? null : scenes,
        settings: change?.settings,
      ),
      String.fromCharCodes(graphic.name.runes.take(100)),
      {
        'graphicId': graphicId,
        'sceneNumber': index + 1,
        if (tool == 'auto_time_drawing') 'operation': tool,
        'beforeSeconds': graphic.duration,
        'afterSeconds': graphics[i].duration,
        ...?change?.details,
      },
      segment.contentStart +
          layer.start +
          (tool == 'auto_time_drawing'
                  ? graphics[i].duration
                  : layer.duration) *
              (change == null ? 0.75 : 0.48),
    );
  }
}
