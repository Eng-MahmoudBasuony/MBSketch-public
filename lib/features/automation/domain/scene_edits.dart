part of 'editor_edits.dart';

Future<_EditCandidate> _createVideo(
  EditorCubit editor,
  EditorContext source,
  Map<String, dynamic> args,
  bool Function() current,
) async {
  final scenes = args['scenes'];
  if (scenes is! List) throw VideoStoryboard.invalid;
  final brand = args["brand"] as BrandStyle?;
  final penInk = args['penInk'] as PenInk?;
  final storyboard = VideoStoryboard().build(
    source.project,
    scenes,
    penInk: penInk,
    style: brand ?? VideoStyle.resolve(args['styleId']),
  );
  final narration = args['narration'] as NarrateStoryboard?;
  final (video, actions) = await produceBoard(
    storyboard,
    scenes,
    editor.artworks,
    current,
    autoDirection: args['autoDirection'] == true,
    narration: narration,
  );
  final first = video.scenes.first;
  return _EditCandidate(brand?.embed(video) ?? video, first.name, {
    'operation': 'create_video',
    'directionPlan': ?actions,
    if (narration != null) 'voice': narration.script.voice,
    if (penInk != null)
      'penInk': {'style': penInk.style.name, 'strength': penInk.strength},
    if (brand != null) 'brandName': brand.profile.name,
    if (args['styleId'] != null) 'styleId': args['styleId'],
    'sceneNumber': 1,
    'sceneCount': video.scenes.length,
    'graphicCount': video.scenes.fold<int>(0, (n, s) => n + s.graphics.length),
  }, first.graphics.fold<double>(0, (n, g) => n + g.duration) - 0.000001);
}

Future<_EditCandidate> _syncScene(
  EditorCubit editor,
  EditorContext source,
  ProjectPlan plan,
  int index,
  Map<String, dynamic> args,
  bool Function() current,
  NarrationServices? narration,
) async {
  final scene = source.project.scenes[index];
  if (source.selection.isNotEmpty) {
    throw const EditFailure('CLEAR_SELECTION');
  }
  final segment = plan.segments[index];
  final sync = await syncNarration(
    segment.plan,
    source.project.settings,
    args['layerCounts'],
    current,
    store: editor.artworks,
    semantic: args['semantic'],
    speech: narration?.speech,
    match: narration?.match,
  );
  final project = identical(sync.scene, scene)
      ? source.project
      : source.project.copyWith(
          scenes: [...source.project.scenes]..[index] = sync.scene,
        );
  return _EditCandidate(project, scene.name, {
    'sceneNumber': index + 1,
    ...sync.details,
  }, segment.contentStart + sync.preview);
}
