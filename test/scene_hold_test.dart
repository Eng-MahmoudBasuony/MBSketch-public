import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'legacy, copy and saved scenes preserve hold and sanitize invalid input',
    () {
      expect(Scene.fromJson({}).holdDuration, 0);
      final scene = Scene(holdDuration: 10);
      expect(
        Scene.fromJson(scene.copyWith(name: 'copy').toJson()).holdDuration,
        10,
      );
      for (final bad in [-1, double.nan, double.infinity, 'bad']) {
        expect(Scene.fromJson({'FlutterHoldDuration': bad}).holdDuration, 0);
      }
    },
  );
  test(
    'hold extends scene, narration and export without slowing artwork',
    () async {
      final store = ArtworkStore();
      try {
        final scene = Scene(
          holdDuration: 3,
          voiceover: const AudioClip(name: 'voice.wav', data: 'voice-data'),
          graphics: [
            Graphic(
              svg: '<svg width="100" height="100"><path d="M0 0L100 100" stroke="red"/></svg>',
              duration: 1,
            ),
          ],
        );
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(
              hand: 4,
              transition: Transition.none,
            ),
            scenes: [scene, Scene()],
          ),
          store,
        );
        expect(plan.segments.first.plan.duration, 4);
        expect(plan.segments.first.plan.graphics.single.duration, 1);
        expect(plan.segments[1].contentStart, 4);
        expect(resolveAudioRegions(plan).single.duration, 4);
        expect(exportSceneFrameCount(plan.segments.first), 120);
        final renderer = DoodleRenderer(store);
        final complete = await renderer.frame(plan, 1);
        final hold = await renderer.frame(plan, 3);
        final exported = await renderer.frame(
          plan,
          3,
          exportSample: const ExportSample(3, sceneIndex: 0, sceneTime: 3),
        );
        try {
          expect(
            (await complete.toByteData())!.buffer.asUint8List(),
            (await hold.toByteData())!.buffer.asUint8List(),
          );
          expect(
            (await exported.toByteData())!.buffer.asUint8List(),
            (await hold.toByteData())!.buffer.asUint8List(),
          );
        } finally {
          complete.dispose();
          hold.dispose();
          exported.dispose();
        }
        final legacy = await ScenePlan.build(
          scene.copyWith(holdDuration: 0),
          plan.project.settings,
          store,
        );
        expect(legacy.duration, 1);
        final camera = await ScenePlan.build(
          scene.copyWith(cameras: [CameraMove(end: 5)]),
          plan.project.settings,
          store,
        );
        expect(camera.duration, 8);
        final empty = await ScenePlan.build(
          Scene(holdDuration: 2),
          plan.project.settings,
          store,
        );
        expect(empty.duration, 2);
      } finally {
        await store.dispose();
      }
    },
  );
}
