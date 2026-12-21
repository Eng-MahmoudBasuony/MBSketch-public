import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_footprint.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/hand_framing.dart';
import 'package:mbsketch/core/rendering/ink_hand_painter.dart';
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const settings = ProjectSettings(hand: 2);
  late ArtworkStore store;
  setUp(() async {
    store = ArtworkStore();
    await store.loadHands();
  });
  tearDown(() => store.dispose());

  Future<HandFraming> build({bool manual = false, double hold = 1}) async {
    Graphic title(double y) => Graphic(
      text: 'تردد',
      font: 'Noto Sans Arabic',
      x: 330,
      y: y,
      width: 240,
      height: 60,
      fontSize: 48,
      duration: 1,
      sourceJson: const {writingKey: automaticGuide},
    );
    final scene = await ScenePlan.build(
      Scene(
        graphics: [title(50), title(440)],
        holdDuration: hold,
        cameras: [if (manual) CameraMove(start: 1, end: 1.5, toZoom: 1.15)],
      ),
      settings,
      store,
    );
    final track = GripTrack.forScene(
      scene,
      settings.size,
      gripShape(store, settings)!,
    );
    expect(track.supportsFraming, isTrue);
    final result = HandFraming.forTrack(scene, track);
    expect(HandFraming.forTrack(scene, track), same(result));
    return result;
  }

  test(
    'edge fitting preserves the contact pose and bounds scale speed',
    () async {
      final plan = await build();
      expect(plan.scaleAt(.2), greaterThan(plan.scaleAt(1.8)));
      const pose = InkHandPose(
        Offset(340, 460),
        .55,
        (angle: .12, tilt: .02),
        null,
        1,
      );
      final adjusted = plan.adapt(pose, 1.8);
      expect(adjusted.point, pose.point);
      expect(adjusted.wrist, pose.wrist);
      expect(adjusted.grip, pose.grip);
      final scales = [for (var i = 0; i <= 120; i++) plan.scaleAt(i / 60)];
      for (var i = 120; i > 0; i--) {
        expect(plan.scaleAt(i / 60), scales[i]);
        expect(
          (scales[i] - scales[i - 1]).abs(),
          lessThanOrEqualTo(.34 / 60 + 1e-9),
        );
      }
    },
  );

  test(
    'automatic framing contains the board and returns to original size',
    () async {
      final plan = await build();
      const source = CameraState(1, Offset.zero);
      final camera = plan.camera(source, 1.5);
      expect(camera.scale, lessThan(1));
      expect(camera.scale, greaterThanOrEqualTo(.89));
      expect(camera.translate.dx, greaterThanOrEqualTo(0));
      expect(
        camera.translate.dx + settings.size.width * camera.scale,
        lessThanOrEqualTo(settings.size.width),
      );
      expect(plan.camera(source, 3).scale, 1);
      expect(plan.camera(source, 3).translate, Offset.zero);
    },
  );

  test('manual keyframes and short holds retain their camera', () async {
    const original = CameraState(1.15, Offset(-35, -45));
    for (final plan in [await build(manual: true), await build(hold: .1)]) {
      expect(plan.camera(original, 1.25), same(original));
    }
  });
}
