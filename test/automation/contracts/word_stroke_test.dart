import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/automation/domain/narration/sync_narration.dart';

import 'narration_sync_test.dart' show audio;
import 'speech_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'spoken cue reaches the second stroke after saving and reopening',
    () async {
      const settings = ProjectSettings();
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final repo = WaveformRepository(
        decode: (_) async => Waveform(List.filled(150, .8), 3),
      );
      final g = Graphic(
        svg: '''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" data-mbsketch-reveal="centerline">
      <path d="M 0 0 L 100 100" stroke="#123456" stroke-width="3" fill="none"/>
      <path d="M 90 100 L 10 100" stroke="#123456" stroke-width="3" fill="none"/>
    </svg>''',
      );
      final scene = Scene(graphics: [g], audioClips: [audio]);
      final plan = await ScenePlan.build(scene, settings, store);
      final sync = await syncNarration(
        plan,
        settings,
        null,
        () => true,
        repository: repo,
        speech: SpeechFixture.new,
        semantic: {
          'targets': [
            {
              'graphicId': g.id,
              'stroke': 2,
              'terms': ['خادم'],
            },
          ],
        },
      );
      final saved = DoodleProject.decode(
        DoodleProject(scenes: [sync.scene]).encode(),
      );
      final reopened = await ScenePlan.build(
        saved.scenes.single,
        settings,
        store,
      );
      final layer = reopened.graphics.single;
      final start = layer.pacing!.motion.strokeStart(2)!;
      expect(layer.progress(1.2), closeTo(start, 1e-7));
      expect(layer.progress(1.19), lessThan(start));
      expect(layer.progress(1.21), greaterThan(start));
      final reset = await syncNarration(
        reopened,
        settings,
        null,
        () => true,
        repository: repo,
      );
      final plain = await ScenePlan.build(reset.scene, settings, store);
      expect(plain.graphics.single.voiceClock!.knots, isEmpty);
    },
  );
}
