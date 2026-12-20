part of 'editor_edits.dart';

Future<_EditCandidate> _traceEdit(
  EditorCubit editor,
  EditorContext source,
  double sceneStart,
  GraphicPlan layer,
  int index,
  int i,
  Map<String, dynamic> args,
  bool Function() current,
  NarrationServices? services,
) async {
  final project = source.project;
  final scene = project.scenes[index];
  final graphic = layer.graphic;
  final separate = args.containsKey('separate');
  if (args.containsKey('autoTiming') && args['autoTiming'] is! bool) {
    throw const EditFailure('INVALID_TRACE_OPTIONS');
  }
  final trace = separate
      ? await separateArtwork(
          layer,
          editor.artworks,
          project.settings,
          args,
          current,
          services?.separate,
        )
      : await traceImage(graphic, project.settings, args);
  final timing = <String, dynamic>{};
  if (!separate && args['autoTiming'] == true) {
    final ink = trace.layers.first;
    final result = timeDrawing(
      ink,
      await editor.artworks.load(ink),
      project.settings,
    );
    trace.layers[0] = result.graphic;
    timing.addAll(result.details);
  }
  final finish = args['keepColor'] != false;
  final ids = trace.layers
      .take(trace.layers.length - (finish ? 1 : 0))
      .map((g) => g.id)
      .toList();
  final preview = separate
      ? trace.layers
                .take(ids.length)
                .fold<double>(
                  -graphic.delay,
                  (t, g) => t + g.delay + g.duration,
                ) *
            .96
      : trace.layers.first.duration * .87;
  final graphics = expandTrace(scene.graphics, i, trace.layers);
  final scenes = [...project.scenes]
    ..[index] = scene.copyWith(graphics: graphics);
  return _EditCandidate(project.copyWith(scenes: scenes), graphic.name, {
    'operation': 'trace_image',
    ...timing,
    'sceneNumber': index + 1,
    'graphicId': graphic.id,
    'strokeCount': trace.count,
    if (separate) ...{'partIds': ids, 'partCount': ids.length},
    if (finish) 'colorGraphicId': trace.layers.last.id,
  }, sceneStart + layer.start + preview);
}
