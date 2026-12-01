import 'dart:convert';
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'shared hand renderer paints imported nib at calibrated endpoint',
    () async {
      final source = ui.PictureRecorder();
      Canvas(source).drawRect(
        const Rect.fromLTWH(0, 0, 20, 20),
        Paint()..color = const Color(0xffff0000),
      );
      final picture = source.endRecording();
      final image = await picture.toImage(20, 20);
      picture.dispose();
      final store = ArtworkStore();
      store.customHands['fixture'] = image;
      store.customHandSizes['fixture'] = const Size(20, 20);
      for (final scale in [.5, 1.0, 2.0]) {
        final recorder = ui.PictureRecorder();
        DoodleRenderer(store).paintHand(
          Canvas(recorder),
          ProjectSettings(
            hand: 5,
            customHand: 'fixture',
            customHandPlacement: CustomHandPlacement(
              tipX: .5,
              tipY: .5,
              scale: .5,
            ),
          ),
          InkHandPose(const Offset(50, 50), scale),
        );
        final rendered = recorder.endRecording();
        final frame = await rendered.toImage(100, 100);
        rendered.dispose();
        final rgba = (await frame.toByteData())!;
        expect(rgba.getUint8((50 * 100 + 50) * 4), 255);
        expect(rgba.getUint8((75 * 100 + 75) * 4 + 3), 0);
        frame.dispose();
      }
      store.dispose();
    },
  );
  test(
    'legacy placement is unchanged and calibrated nib follows every zoom',
    () {
      const point = Offset(80, 90), image = Size(200, 100);
      expect(
        CustomHandPlacement.legacy.placement(point, image, .5),
        const Rect.fromLTWH(80, 90, 100, 50),
      );
      final calibrated = CustomHandPlacement(tipX: .25, tipY: .75, scale: .4);
      for (final zoom in [.1, .5, 1.0, 2.0]) {
        final rect = calibrated.placement(point, image, zoom);
        expect(
          rect.topLeft + Offset(rect.width * .25, rect.height * .75),
          point,
        );
        expect(rect.width, closeTo(200 * zoom * .4, 1e-9));
      }
    },
  );
  test('calibration survives save and reset without stale source keys', () {
    final value = CustomHandPlacement(tipX: .2, tipY: .6, scale: .3);
    final settings = ProjectSettings(
      hand: 5,
      customHand: 'asset',
      customHandPlacement: value,
    );
    final reopened = ProjectSettings.fromJson(
      jsonDecode(jsonEncode(settings.toJson())),
    );
    expect(reopened.customHandPlacement, value);
    expect(
      reopened
          .copyWith(customHandPlacement: CustomHandPlacement.legacy)
          .toJson()
          .containsKey('MBSketchCustomHandPlacement'),
      isFalse,
    );
    expect(
      ProjectSettings.fromJson({'HandStyle': 5}).customHandPlacement,
      CustomHandPlacement.legacy,
    );
    expect(ProjectSettings(hand: 6, customHandPlacement: value).hand, 6);
  });
  test(
    'invalid imported calibration falls back, explicit invalid edits reject',
    () {
      for (final invalid in [
        null,
        'bad',
        {},
        {'tipX': -1, 'tipY': 0, 'scale': 1},
        {'tipX': 0, 'tipY': 0, 'scale': double.infinity},
      ]) {
        expect(
          CustomHandPlacement.fromJson(invalid),
          CustomHandPlacement.legacy,
        );
      }
      expect(
        () => CustomHandPlacement(tipX: double.nan, tipY: 0, scale: 1),
        throwsArgumentError,
      );
      expect(
        () => CustomHandPlacement(tipX: 0, tipY: 2, scale: 1),
        throwsArgumentError,
      );
    },
  );
}
