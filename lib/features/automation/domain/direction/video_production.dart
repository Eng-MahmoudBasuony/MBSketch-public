import 'explanation_plan.dart';
import 'visual_story.dart';
import 'semantic_scene_graph.dart';
import 'story_order.dart';
import 'scene_readability.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/rendering/artwork.dart';
import '../tracing/storyboard_illustrations.dart';
import '../narration/narrate_storyboard.dart';
import 'board_director.dart';
import 'cinematic_camera.dart';
import 'diagram_layout.dart';
import 'drawing_order.dart';
import 'speech_diagram.dart';

Future<(DoodleProject, List<Map<String, Object>>?)> produceBoard(
  DoodleProject storyboard,
  List scenes,
  ArtworkStore store,
  bool Function() current, {
  required bool autoDirection,
  NarrateStoryboard? narration,
}) async {
  final direction = autoDirection
      ? directBoard(storyboard, scenes, narration?.script)
      : null;
  var board = direction?.project ?? storyboard;
  if (direction != null && narration != null) {
    final transfers = orderTransfers(
      board,
      scenes,
      narration.script,
      direction.plan,
    );
    final diagrams = await composeSpeech(transfers, direction.plan, current);
    final sequence = orderStory(diagrams, direction.plan);
    board = sequence.project;
    scenes = sequence.rows;
    narration = NarrateStoryboard(sequence.script, narration.speak);
  }
  if (direction != null) {
    final diagrams = await layoutDiagrams(
      board,
      scenes,
      narration?.script,
      direction.plan,
      current,
    );
    board = diagrams.project;
    scenes = diagrams.rows;
  }
  final timed = narration == null
      ? board
      : await narration.build(board, store, current);
  final graphs = <int, SemanticSceneGraph>{};
  final composed = direction == null
      ? timed
      : await composeReadableScenes(
          timed,
          store,
          direction.plan,
          current,
          script: narration?.script,
          rows: scenes,
          graphs: graphs,
        );
  var framed = composed;
  if (direction != null && narration != null) {
    final story = directVisualStory(
      composed,
      scenes,
      narration.script,
      graphs,
      direction.plan,
    );
    scenes = story.rows;
    framed = directCamera(
      story.project,
      story.script,
      direction.plan,
      graphs: graphs,
    );
    framed = planExplanations(framed, story.script, graphs, direction.plan);
  }
  final video = await drawIllustrations(framed, scenes, store, current);
  return (video, direction?.plan);
}
