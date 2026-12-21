import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/explanatory_motion.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/explanation/explanation_track.dart';
import 'package:mbsketch/core/rendering/explanation/packet_timing.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/direction/explanation_plan.dart';
import 'package:mbsketch/features/automation/domain/direction/scene_readability.dart';
import 'package:mbsketch/features/automation/domain/direction/semantic_scene_graph.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'quality_cases.dart';
import 'quality_storyboard.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a single task waits at a junction until its next arrow is ready', () {
    final a = PacketTiming('a', 'b', 1, 6), b = PacketTiming('b', 'c', 3, 6);
    a.link([a, b]);
    expect(a.end, b.start);
    expect(a.progress(.8), 1);
    expect(a.visibility(1), 1);
    expect(b.visibility(0), 1);
    expect(b.visibility(1), 0);
  });
  for (final sample in QualityCase.values) {
    test(
      '${sample.name} only moves completed drawings and survives seeking and reload',
      () async {
        final store = ArtworkStore();
        addTearDown(store.dispose);
        final settings = ProjectSettings(
          videoWidth: sample.width,
          videoHeight: sample.height,
          hand: 2,
        );
        final args = sample.args;
        final rows = args['scenes'] as List;
        (rows.first as Map)['hold'] = 4.0;
        final script = VideoScript.parse(args['narration'], rows);
        final graphs = <int, SemanticSceneGraph>{};
        final source = await composeReadableScenes(
          VideoStoryboard().build(DoodleProject(settings: settings), rows),
          store,
          [],
          () => true,
          graphs: graphs,
          rows: rows,
          script: script,
        );
        final directed = planExplanations(source, script, graphs, []);
        final board = DoodleProject.decode(directed.encode());
        final scene = board.scenes.single;
        final original = await ScenePlan.build(
          source.scenes.single,
          settings,
          store,
        );
        final plan = await ScenePlan.build(scene, settings, store);
        final track = ExplanationTrack.forScene(plan);
        expect(ExplanationTrack.forScene(original), isNull);
        expect(track?.length, sample == QualityCase.queue ? 2 : 1);
        expect(plan.duration, original.duration);
        expect(
          plan.graphics.map((g) => (g.graphic.id, g.start, g.playbackEnd)),
          original.graphics.map((g) => (g.graphic.id, g.start, g.playbackEnd)),
        );
        final renderer = DoodleRenderer(store);
        Future<List<int>> pixels(
          double time, {
          bool enabled = true,
          bool editing = false,
        }) async {
          final rec = PictureRecorder();
          final canvas = Canvas(rec)..scale(.25);
          renderer.paintInk(
            canvas,
            settings,
            plan.paintOrder,
            time,
            explanation: enabled ? track : null,
            editing: editing,
            showHand: false,
          );
          final picture = rec.endRecording();
          final image = await picture.toImage(
            sample.width ~/ 4,
            sample.height ~/ 4,
          );
          final bytes = await image.toByteData();
          image.dispose();
          picture.dispose();
          return bytes!.buffer.asUint8List();
        }

        final writing = plan.graphics.last.playbackEnd - .25;
        expect(await pixels(writing), await pixels(writing, enabled: false));
        final at =
            plan.graphics.last.playbackEnd +
            (sample == QualityCase.queue ? .55 : 1.2);
        final moving = await pixels(at);
        expect(moving, isNot(equals(await pixels(at, enabled: false))));
        expect(await pixels(.75), await pixels(.75, enabled: false));
        expect(await pixels(at), moving);
        expect(
          await pixels(at, editing: true),
          await pixels(at, editing: true, enabled: false),
        );
        final broken = scene.copyWith(
          sourceJson: {
            explanatoryMotionKey: [
              null,
              {'kind': 'orbit', 'from': 'deleted'},
            ],
          },
        );
        expect(
          ExplanationTrack.forScene(
            await ScenePlan.build(broken, settings, store),
          )?.length,
          0,
        );
        final locked = scene.copyWith(
          graphics: [for (final g in scene.graphics) g.copyWith(locked: true)],
        );
        expect(
          ExplanationTrack.forScene(
            await ScenePlan.build(locked, settings, store),
          )?.length,
          0,
        );
      },
    );
  }
}
