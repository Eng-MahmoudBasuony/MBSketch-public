import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_crop_bounds.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_repair.dart';

void main() {
  test('disconnected glyph tails grow without consuming a touching frame', () {
    const w = 100, h = 100;
    final pixels = Uint8List(w * h * 4);
    void ink(int x, int y) {
      pixels[(y * w + x) * 4 + 3] = 255;
    }

    for (var x = 0; x < 100; x++) {
      ink(x, 20);
    }
    for (var y = 28; y < 42; y++) {
      ink(45, y);
    }
    final before = Uint8List.fromList(pixels);
    final result = completeReferenceCrop(
      pixels,
      w,
      h,
      const Rect.fromLTWH(.3, .2, .3, .2),
    );
    expect(result.bottom, greaterThan(.42));
    expect(result.left, greaterThan(.25));
    expect(result.right, lessThan(.65));
    expect(pixels, before);
  });

  test('contained lettering and outline ownership is name/order independent and manual-safe', () {
    const w = 40, h = 30;
    final pixels = Uint8List(w * h * 4)..fillRange(0, w * h * 4, 255);
    for (var x = 2; x < 38; x++) {
      for (final y in [2, 27]) {
        pixels.fillRange((y * w + x) * 4, (y * w + x) * 4 + 3, 0);
      }
    }
    for (var y = 2; y < 28; y++) {
      for (final x in [2, 37]) {
        pixels.fillRange((y * w + x) * 4, (y * w + x) * 4 + 3, 0);
      }
    }
    for (var y = 10; y < 20; y++) {
      pixels.fillRange((y * w + 15) * 4, (y * w + 15) * 4 + 3, 0);
    }
    final input = <String, Object>{
      'width': w,
      'height': h,
      'pixels': pixels,
      'crops': [
        const Rect.fromLTWH(0, 0, 1, 1),
        const Rect.fromLTWH(.25, .25, .25, .5),
      ],
      'masks': <List<List<Offset>>>[
        [
          [
            Offset.zero,
            const Offset(1, 0),
            const Offset(1, 1),
            const Offset(0, 1),
          ],
        ],
        [
          [
            const Offset(.3, .3),
            const Offset(.45, .3),
            const Offset(.45, .5),
            const Offset(.3, .5),
          ],
        ],
      ],
      'ids': ['frame', 'نص English'],
      'automatic': [true, true],
    };
    final owners = completeAutomaticCutoutOwnership(input);
    expect(owners[18 * w + 15], 1);
    expect(owners[2 * w + 15], 0);
    final manual = completeAutomaticCutoutOwnership({
      ...input,
      'automatic': [true, false],
    });
    expect(manual[18 * w + 15], 0);
    expect(manual[12 * w + 15], 1);
  });

  test('automatic crop does not grow to a mostly external neighbour', () {
    const w = 100, h = 100;
    final pixels = Uint8List(w * h * 4);
    for (var y = 38; y < 48; y++) {
      for (var x = 40; x < 60; x++) {
        pixels[(y * w + x) * 4 + 3] = 255;
      }
    }
    final crop = completeReferenceCrop(
      pixels,
      w,
      h,
      const Rect.fromLTWH(.3, .2, .4, .2),
    );
    expect(crop.bottom, lessThanOrEqualTo(.42));
  });

  test(
    'soft touching connectors retain their fringe independently of frame order',
    () {
      const w = 80, h = 50;
      final pixels = Uint8List(w * h * 4);
      for (var y = 10; y < 30; y++) {
        for (var x = 5; x < 50; x++) {
          final i = (y * w + x) * 4;
          if (x > 7 && x < 47 && y > 12 && y < 27) {
            pixels.fillRange(i, i + 3, 255);
          }
          pixels[i + 3] = 255;
        }
      }
      for (var y = 30; y < 34; y++) {
        for (var x = 30; x < 75; x++) {
          pixels[(y * w + x) * 4 + 3] = y == 33 ? 60 : 180;
        }
      }
      final before = Uint8List.fromList(pixels);
      List<Offset> rectangle(Rect r) => [
        r.topLeft,
        r.topRight,
        r.bottomRight,
        r.bottomLeft,
      ];
      final crops = [
        const Rect.fromLTRB(.03, .16, .66, .74),
        const Rect.fromLTRB(.35, .55, .98, .75),
      ];
      final masks = <List<List<Offset>>>[
        [
          rectangle(const Rect.fromLTRB(.03, .16, .46, .74)),
          rectangle(const Rect.fromLTRB(.46, .16, .66, .6)),
        ],
        [rectangle(const Rect.fromLTRB(.46, .6, .98, .75))],
      ];
      for (final reverse in [false, true]) {
        final owners = completeAutomaticCutoutOwnership({
          'width': w,
          'height': h,
          'pixels': pixels,
          'crops': reverse ? crops.reversed.toList() : crops,
          'masks': reverse ? masks.reversed.toList() : masks,
          'ids': reverse ? ['سهم', 'frame'] : ['frame', 'سهم'],
          'automatic': [true, true],
        });
        expect(owners[31 * w + 32], reverse ? 0 : 1);
        expect(owners[33 * w + 32], reverse ? 0 : 1);
        expect(owners[28 * w + 32], reverse ? 1 : 0);
      }
      expect(pixels, before);
    },
  );

  test('crop repair preserves world positions, identity, timing and repeats safely', () {
    final original = Graphic(
      id: 'g',
      x: 100,
      y: 200,
      width: 300,
      height: 100,
      rotation: .4,
      duration: 7,
      delay: 3,
      sourceJson: const {'FlutterReferenceSource': {}},
    );
    final incoming = original.copyWith(
      svg: 'new',
      sourceJson: const {
        'FlutterReferenceSource': {},
        'FlutterReferenceCropRepair': {
          'original': [.2, .2, .3, .1],
          'repaired': [.19, .19, .32, .12],
        },
      },
    );
    final scenes = [
      Scene(id: 'scene', graphics: [original]),
    ];
    final update = [
      Scene(graphics: [incoming], sourceJson: const {referenceRepairKey: true}),
    ];
    final result = applyReferenceSceneResults(scenes, update);
    final repaired = result.single.graphics.single;
    expect(repaired.rect.center.dx, closeTo(original.rect.center.dx, 1e-8));
    expect(repaired.rect.center.dy, closeTo(original.rect.center.dy, 1e-8));
    expect(repaired.width, closeTo(320, 1e-8));
    expect(repaired.height, closeTo(120, 1e-8));
    expect(repaired.duration, 7);
    expect(repaired.delay, 3);
    expect(repaired.id, original.id);
    expect(result.single.id, 'scene');
    expect(
      applyReferenceSceneResults(result, update).single.toJson(),
      result.single.toJson(),
    );
    expect(scenes.single.graphics.single.svg, isNull);
  });
}
