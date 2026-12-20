import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/narrated_hand.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/voice_clock.dart';
import 'package:mbsketch/core/rendering/wrist_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('saved pressure-only lettering upgrades only on explicit resync', () {
    final g = Graphic(
      text: 'FTP',
      duration: 1,
      sourceJson: const {
        writingKey: latinGuide,
        strokePressureKey: true,
        voiceClockKey: {
          'spans': [
            [0, 1],
          ],
        },
      },
    );
    final old = DoodleProject(
      scenes: [
        Scene(graphics: [g]),
      ],
    );
    final saved = DoodleProject.decode(old.encode())
        .scenes
        .single
        .graphics
        .single;
    expect(saved.sourceJson, isNot(contains(pressureInkKey)));
    final upgraded = enableNarratedHand(saved);
    expect(upgraded.sourceJson, {...saved.sourceJson, pressureInkKey: true});
    expect(saved.sourceJson, isNot(contains(pressureInkKey)));
    expect(enableNarratedHand(upgraded), same(upgraded));
  });
  test(
    'narrated writing works without a color finish and respects pauses',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final plain = Graphic(
        text: 'flutter',
        fontSize: 80,
        duration: 2,
        sourceJson: const {writingKey: latinGuide},
      );
      expect(enableNarratedHand(plain), same(plain));
      final legacy = plain.copyWith(
        sourceJson: {
          ...plain.sourceJson,
          voiceClockKey: {
            'spans': [
              [0, .75],
              [1.25, 2],
            ],
          },
        },
      );
      final updated = enableNarratedHand(legacy);
      expect(updated.sourceJson[strokePressureKey], true);
      expect(enableNarratedHand(updated), same(updated));
      final original = Scene(graphics: [legacy]);
      final current = original.copyWith(graphics: [updated]);
      const settings = ProjectSettings(entrance: Entrance.handDrawn);
      final old = await ScenePlan.build(original, settings, store);
      final plan = await ScenePlan.build(current, settings, store);
      expect(old.graphics.single.wrist, isNull);
      expect(plan.duration, old.duration);
      final layer = plan.graphics.single;
      expect(layer.transfer, isNull);
      expect(layer.wrist, isNotNull);
      final hold = plan.paintOrder.handAt(layer.start + .8);
      expect(hold.joints, isNotNull);
      expect(plan.paintOrder.handAt(layer.start + 1.2), hold);
      expect(plan.paintOrder.handAt(layer.start + 1.6), isNot(hold));
      expect(
        layer.graphic.sourceJson[voiceClockKey],
        legacy.sourceJson[voiceClockKey],
      );
    },
  );
}
