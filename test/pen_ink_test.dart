import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/contour_ink.dart';
import 'package:mbsketch/core/rendering/ink_response.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'old documents omit the pen profile and malformed sensitivity is bounded',
    () {
      const key = 'MBSketchPenInkV1';
      expect(const ProjectSettings().toJson(), isNot(contains(key)));
      expect(
        decodePenInk({'style': 'unknown', 'strength': 'high'}),
        defaultPenInk,
      );
      expect(decodePenInk({'strength': -3}).strength, 0);
      expect(decodePenInk({'strength': 120}).strength, 100);
      for (final style in PenStyle.values) {
        final ink = (style: style, strength: 45);
        final project = DoodleProject(
          settings: ProjectSettings(retainPressureInk: true, penInk: ink),
          scenes: [Scene()],
        );
        final saved = DoodleProject.decode(project.encode()).settings;
        expect(saved.penInk, ink);
        expect(
          saved.copyWith(penInk: defaultPenInk).toJson(),
          isNot(contains(key)),
        );
      }
    },
  );

  for (final style in PenStyle.values) {
    test('$style sensitivity controls both width and density', () {
      final fixed = (style: style, strength: 0);
      final medium = (style: style, strength: 50);
      final full = (style: style, strength: 100);
      expect(fixed.sample(0, 1), fixed.sample(1, 1));
      for (final measure in <double Function(InkSample)>[
        (s) => s.width,
        (s) => s.density,
      ]) {
        double range(PenInk ink) =>
            measure(ink.sample(.9, 1)) - measure(ink.sample(.1, 1));
        expect(range(medium), greaterThan(0));
        expect(range(full), greaterThan(range(medium)));
      }
    });
  }
  test('profiles remain distinct on canvas without moving the nib or changing legacy pixels', () async {
    final line =
        (Path()
              ..moveTo(18, 15)
              ..lineTo(18, 125))
            .computeMetrics()
            .single;
    final motion = (InkMotionBuilder()..add(line, 12, reverse: true)).build()!;
    Future<Uint8List> draw(
      PenStyle style, {
      bool retain = true,
      double progress = 1,
    }) async {
      final record = PictureRecorder();
      final tip = motion.paintAt(
        Canvas(record),
        progress,
        const Color(0xff234567),
        pressureRotation: 0,
        retainPressure: retain,
        penInk: (style: style, strength: 100),
      );
      expect(tip, motion.at(progress));
      final pic = record.endRecording();
      final image = await pic.toImage(36, 140);
      final data = await image.toByteData();
      image.dispose();
      pic.dispose();
      return data!.buffer.asUint8List();
    }

    final original = await draw(PenStyle.classic, retain: false, progress: .6);
    final results = <Uint8List>[];
    for (final style in PenStyle.values) {
      expect(await draw(style, retain: false, progress: .6), original);
      final pixels = await draw(style);
      expect(await draw(style, progress: .6), isNot(equals(pixels)));
      expect(await draw(style), pixels);
      for (final other in results) {
        expect(pixels, isNot(equals(other)));
      }
      results.add(pixels);
    }
  });
}
