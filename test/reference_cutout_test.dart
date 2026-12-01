import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart';
import 'package:mbsketch/features/reference_studio/application/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/application/ports/reference_vectorizer.dart';

import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

const cloud = [Offset(0, 0), Offset(1, 0), Offset(1, .45), Offset(0, .45)];
const dot = [Offset(.8, .5), Offset(1, .5), Offset(1, .7), Offset(.8, .7)];
Future<Uint8List> fixture() async {
  final rec = PictureRecorder();
  final c = Canvas(rec);
  c.drawRect(
    const Rect.fromLTWH(0, 0, 100, 40),
    Paint()..color = const Color(0xff224488),
  );
  c.drawCircle(
    const Offset(90, 60),
    8,
    Paint()..color = const Color(0xff224488),
  );
  c.drawRect(
    const Rect.fromLTWH(0, 50, 75, 50),
    Paint()..color = const Color(0xffdd3322),
  );
  final pic = rec.endRecording();
  final im = await pic.toImage(100, 100);
  final png = (await im.toByteData(format: ImageByteFormat.png))!.buffer
      .asUint8List();
  im.dispose();
  pic.dispose();
  return png;
}

Future<List<int>> pixel(Uint8List png, int x, int y) async {
  final codec = await instantiateImageCodec(png);
  final im = (await codec.getNextFrame()).image;
  codec.dispose();
  final bytes = (await im.toByteData(format: ImageByteFormat.rawRgba))!.buffer
      .asUint8List();
  final result = bytes.sublist(
    (y * im.width + x) * 4,
    (y * im.width + x) * 4 + 4,
  );
  im.dispose();
  return result;
}

class MaskImages extends helpers.FakeImages {
  MaskImages(super.bytes);
  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async => [
    {
      'name': 'Bubble and thought dot',
      'x': 0,
      'y': 0,
      'width': 1,
      'height': 1,
      'contours': cutoutJson([cloud, dot]),
    },
    {
      'name': 'Head',
      'x': 0,
      'y': 0,
      'width': 1,
      'height': 1,
      'contours': cutoutJson([
        [
          const Offset(0, .5),
          const Offset(.75, .5),
          const Offset(.75, 1),
          const Offset(0, 1),
        ],
      ]),
    },
  ];
}

class RecordingTracer implements ReferenceVectorizer {
  final inputs = <Uint8List>[];
  @override
  Future<String> trace(Uint8List png) async {
    inputs.add(png);
    return '<svg width="100" height="100"><path d="M0 0L10 10"/></svg>';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('joint ownership follows colour boundaries and is independent of draw order', () {
    final pixels = Uint8List(10 * 4 * 4);
    for (var n = 0; n < 40; n++) {
      pixels[n * 4 + (n % 10 < 6 ? 0 : 2)] = 255;
      pixels[n * 4 + 3] = 255;
    }
    final a = [
      const Offset(0, 0),
      const Offset(.7, 0),
      const Offset(.7, 1),
      const Offset(0, 1),
    ];
    final b = [
      const Offset(.4, 0),
      const Offset(1, 0),
      const Offset(1, 1),
      const Offset(.4, 1),
    ];
    Map<String, Object> input(bool reverse) => {
      'pixels': pixels,
      'width': 10,
      'height': 4,
      'masks': reverse
          ? [
              [b],
              [a],
            ]
          : [
              [a],
              [b],
            ],
    };
    final forward = resolveCutoutOwnership(input(false))!;
    final reverse = resolveCutoutOwnership(input(true))!;
    for (var n = 0; n < 40; n++) {
      expect(forward[n], n % 10 < 6 ? 0 : 1);
      expect(reverse[n], 1 - forward[n]);
    }
    expect(pixels[0], 255);
    expect(
      resolveCutoutOwnership({
        ...input(false),
        'masks': [
          [a],
          [a],
        ],
      }),
      isNull,
    );
  });
  test('automatic ownership preserves the selected union for nested and identical masks', () {
    const full = [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)];
    const inner = [
      Offset(.2, .2),
      Offset(.8, .2),
      Offset(.8, .8),
      Offset(.2, .8),
    ];
    final pixels = Uint8List(100 * 4);
    for (var n = 0; n < 100; n++) {
      pixels[n * 4] = 120;
      pixels[n * 4 + 3] = 255;
    }
    // Transparent pixels stay unassigned, even inside both outlines.
    pixels[55 * 4 + 3] = 0;
    Map<String, Object> input(bool reverse, bool duplicate) => {
      'width': 10,
      'height': 10,
      'pixels': pixels,
      'ids': reverse ? ['title', 'panel'] : ['panel', 'title'],
      'masks': reverse
          ? [
              [duplicate ? full : inner],
              [full],
            ]
          : [
              [full],
              [duplicate ? full : inner],
            ],
    };
    for (final duplicate in [false, true]) {
      final forward = automaticCutoutOwnership(input(false, duplicate));
      final reverse = automaticCutoutOwnership(input(true, duplicate));
      for (var n = 0; n < 100; n++) {
        if (n == 55) {
          expect(forward[n], -1);
          expect(reverse[n], -1);
        } else {
          final inside =
              n % 10 >= 2 && n % 10 < 8 && n ~/ 10 >= 2 && n ~/ 10 < 8;
          expect(forward[n], duplicate ? 0 : (inside ? 1 : 0));
          expect(reverse[n], 1 - forward[n]);
        }
      }
      expect(
        automaticCutoutOwnership(input(false, duplicate)),
        orderedEquals(forward),
      );
    }
    expect(pixels[0], 120);
  });

  test('automatic ownership retains the existing colour-aware solution', () {
    final pixels = Uint8List(40 * 4);
    for (var n = 0; n < 40; n++) {
      pixels[n * 4 + (n % 10 < 6 ? 0 : 2)] = 255;
      pixels[n * 4 + 3] = 255;
    }
    final input = <String, Object>{
      'width': 10,
      'height': 4,
      'pixels': pixels,
      'ids': ['a', 'b'],
      'masks': [
        [
          [
            const Offset(0, 0),
            const Offset(.7, 0),
            const Offset(.7, 1),
            const Offset(0, 1),
          ],
        ],
        [
          [
            const Offset(.4, 0),
            const Offset(1, 0),
            const Offset(1, 1),
            const Offset(.4, 1),
          ],
        ],
      ],
    };
    expect(
      automaticCutoutOwnership(input),
      orderedEquals(resolveCutoutOwnership(input)!),
    );
  });

  test(
    'resolved cutouts keep source colours, persist and do not retrace on retry',
    () async {
      final rec = PictureRecorder();
      final canvas = Canvas(rec);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 60, 100),
        Paint()..color = const Color(0xffff0000),
      );
      canvas.drawRect(
        const Rect.fromLTWH(60, 0, 40, 100),
        Paint()..color = const Color(0xff0000ff),
      );
      final pic = rec.endRecording();
      final im = await pic.toImage(100, 100);
      final bytes = (await im.toByteData(format: ImageByteFormat.png))!.buffer
          .asUint8List();
      im.dispose();
      pic.dispose();
      final png = base64Encode(bytes);
      final masks = [
        [
          const Offset(0, 0),
          const Offset(.7, 0),
          const Offset(.7, 1),
          const Offset(0, 1),
        ],
        [
          const Offset(.4, 0),
          const Offset(1, 0),
          const Offset(1, 1),
          const Offset(.4, 1),
        ],
      ];
      final parts = <ReferencePart>[];
      for (var i = 0; i < 2; i++) {
        parts.add(
          ReferencePart(
            id: '$i',
            name: 'Panel $i',
            crop: const Rect.fromLTWH(0, 0, 1, 1),
            image: base64Encode(
              await isolateReferencePixels(bytes, [masks[i]]),
            ),
            cutoutSource: png,
            contours: [masks[i]],
          ),
        );
      }
      final repo = helpers.MemoryReferenceRepository()
        ..doc = ReferenceDocument(
          reference: png,
          boards: [
            ReferenceBoard(
              id: 'b',
              title: 'Panels',
              prompt: '',
              image: png,
              approved: true,
              parts: parts,
            ),
          ],
        );
      final tracer = RecordingTracer();
      ReferenceCubit create() => ReferenceCubit(
        projectId: 'p',
        repository: repo,
        images: MaskImages(bytes),
        planner: FakeStudioAi(),
        model: 'test',
        vectorizer: tracer,
      );
      final c = create();
      await c.load();
      expect(await c.prepareScenes(const Size(100, 100)), isNotNull);
      expect(c.state.document.boards.single.cutoutSignature, isNotNull);
      expect(await pixel(tracer.inputs[0], 55, 50), [255, 0, 0, 255]);
      expect(await pixel(tracer.inputs[0], 65, 50), [0, 0, 0, 0]);
      expect(await pixel(tracer.inputs[1], 55, 50), [0, 0, 0, 0]);
      expect(await pixel(tracer.inputs[1], 65, 50), [0, 0, 255, 255]);
      expect(c.state.document.boards.single.parts.first.cutoutSource, png);
      await c.close();
      final restored = create();
      addTearDown(restored.close);
      await restored.load();
      expect(await restored.prepareScenes(const Size(100, 100)), isNotNull);
      expect(tracer.inputs.length, 2);
      // A subsequent outline edit resolves from the saved original, never a
      // repeatedly trimmed PNG. Moving the other panel out restores red pixels.
      await restored.setCutout('b', '1', [
        [
          const Offset(.8, 0),
          const Offset(1, 0),
          const Offset(1, 1),
          const Offset(.8, 1),
        ],
      ]);
      expect(await restored.prepareScenes(const Size(100, 100)), isNotNull);
      expect(
        await pixel(
          base64Decode(
            restored.state.document.boards.single.parts.first.image!,
          ),
          65,
          50,
        ),
        [0, 0, 255, 255],
      );
    },
  );
  test(
    'automatic nested partition retains every original RGBA pixel exactly once',
    () async {
      final bytes = await fixture();
      Future<Uint8List> decode(Uint8List png) async {
        final codec = await instantiateImageCodec(png);
        final image = (await codec.getNextFrame()).image;
        codec.dispose();
        try {
          return (await image.toByteData(format: ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
        } finally {
          image.dispose();
        }
      }

      final raw = await decode(bytes);
      const whole = [Offset.zero, Offset(1, 0), Offset(1, 1), Offset(0, 1)];
      final masks = [
        [whole],
        [cloud],
      ];
      final owners = automaticCutoutOwnership({
        'pixels': raw,
        'width': 100,
        'height': 100,
        'masks': masks,
        'ids': ['panel', 'title'],
      });
      final layers = <Uint8List>[];
      for (var label = 0; label < 2; label++) {
        layers.add(
          await decode(
            await applyCutoutOwnership(
              await isolateReferencePixels(bytes, masks[label]),
              const Rect.fromLTWH(0, 0, 1, 1),
              owners,
              label,
              100,
              100,
              unmasked: bytes,
            ),
          ),
        );
      }
      for (var n = 0; n < 10000; n++) {
        final visible = layers.where((layer) => layer[n * 4 + 3] > 0).toList();
        if (raw[n * 4 + 3] == 0) {
          expect(visible, isEmpty);
        } else {
          expect(
            visible.length,
            1,
            reason: 'Pixel $n must have exactly one owner',
          );
          expect(
            visible.single.sublist(n * 4, n * 4 + 4),
            raw.sublist(n * 4, n * 4 + 4),
          );
        }
      }
    },
  );

  test('empty outlines are rejected and transparent overlap is harmless', () {
    expect(
      () => readCutoutContours([
        [
          [0, 0],
          [.5, .5],
          [1, 1],
        ],
      ]),
      throwsFormatException,
    );
    expect(
      overlappingCutoutPixels({
        'pixels': Uint8List(400),
        'width': 10,
        'height': 10,
        'masks': [
          [cloud],
          [cloud],
        ],
      }),
      isFalse,
    );
  });
  test('disconnected bubble and dot keep pixels while overlapping head is transparent', () async {
    final source = await fixture();
    final cut = await isolateReferencePixels(source, [
      cloud,
      dot.reversed.toList(),
    ]);
    expect(await pixel(cut, 20, 20), await pixel(source, 20, 20));
    expect(await pixel(cut, 90, 60), await pixel(source, 90, 60));
    expect(await pixel(cut, 20, 60), [0, 0, 0, 0]);
    expect(await isolateReferencePixels(source, []), source);
    expect(
      () => readCutoutContours([
        [
          [double.nan, 0],
          [1, 0],
          [1, 1],
        ],
      ]),
      throwsFormatException,
    );
  });
  test('suggested cutouts persist and conversion consumes isolated pixels, not bounding boxes', () async {
    final bytes = await fixture(), png = base64Encode(bytes);
    final repo = helpers.MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: png,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: 'Scene',
            prompt: '',
            image: png,
            approved: true,
          ),
        ],
      );
    final tracer = RecordingTracer();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: MaskImages(bytes),
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: tracer,
    );
    addTearDown(c.close);
    await c.load();
    await c.suggestRegions('b');
    final b = c.state.document.boards.single;
    expect(b.parts.length, 2);
    expect(b.image, png);
    expect(b.parts.first.cutoutSource, isNotNull);
    final roundtrip = ReferenceDocument.fromJson(c.state.document.toJson());
    expect(roundtrip.boards.single.parts.first.contours, [cloud, dot]);
    await c.prepareScenes(const Size(100, 100));
    expect(tracer.inputs.length, 2);
    expect(await pixel(tracer.inputs[0], 20, 60), [0, 0, 0, 0]);
    expect(await pixel(tracer.inputs[1], 90, 60), [0, 0, 0, 0]);
    final scene = c.state.document.boards.single.toScene(
      const Size(100, 100),
      png,
    );
    final source =
        scene.graphics.first.sourceJson['FlutterReferenceSource'] as Map;
    expect(await pixel(base64Decode(source['png']), 20, 60), [0, 0, 0, 0]);
    expect(c.state.document.boards.single.parts.first.contours, [cloud, dot]);
  });
  test('ambiguous overlapping cutouts convert automatically and remain manually editable', () async {
    final bytes = await fixture(), png = base64Encode(bytes);
    final repo = helpers.MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: png,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: '',
            prompt: '',
            image: png,
            approved: true,
          ),
        ],
      );
    final tracer = RecordingTracer();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: MaskImages(bytes),
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: tracer,
    );
    addTearDown(c.close);
    await c.load();
    await c.suggestRegions('b');
    final ids = c.state.document.boards.single.parts.map((p) => p.id).toList();
    await c.setCutout('b', ids.last, [cloud]);
    expect(await c.prepareScenes(const Size(100, 100)), isNotNull);
    expect(tracer.inputs.length, 2);
    expect(c.state.message, isEmpty);
    final automatic = c.state.document.boards.single;
    expect(automatic.image, png);
    expect(automatic.parts.map((p) => p.id), ids);
    expect(await pixel(base64Decode(automatic.parts.first.image!), 50, 20), [
      0,
      0,
      0,
      0,
    ]);
    expect(await pixel(base64Decode(automatic.parts.last.image!), 50, 20), [
      34,
      68,
      136,
      255,
    ]);
    expect(await pixel(base64Decode(automatic.parts.first.image!), 90, 60), [
      34,
      68,
      136,
      255,
    ]);
    tracer.inputs.clear();
    await c.setCutout('b', ids.last, [
      [
        const Offset(0, .5),
        const Offset(.75, .5),
        const Offset(.75, 1),
        const Offset(0, 1),
      ],
    ]);
    expect(await c.prepareScenes(const Size(100, 100)), isNotNull);
    expect(tracer.inputs.length, 2);
  });
  test('manual isolation is reversible from source and invalidates only its own SVG', () async {
    final bytes = await fixture(), png = base64Encode(bytes);
    final repo = helpers.MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: png,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: '',
            prompt: '',
            image: png,
            approved: true,
            parts: [
              const ReferencePart(
                id: 'a',
                name: 'Bubble',
                crop: Rect.fromLTWH(0, 0, 1, 1),
                svg: 'old',
              ),
              const ReferencePart(
                id: 'other',
                name: 'Other',
                crop: Rect.fromLTWH(0, 0, 1, 1),
                svg: 'unchanged',
              ),
            ],
          ),
        ],
      );
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: MaskImages(bytes),
      planner: FakeStudioAi(),
      model: 'test',
    );
    addTearDown(c.close);
    await c.load();
    await c.setCutout('b', 'a', [cloud]);
    var p = c.state.document.boards.single.parts.first;
    expect(p.svg, isNull);
    expect(p.cutoutSource, isNotNull);
    expect(await pixel(base64Decode(p.image!), 90, 60), [0, 0, 0, 0]);
    await c.setCutout('b', 'a', [cloud, dot]);
    p = c.state.document.boards.single.parts.first;
    expect(
      await pixel(base64Decode(p.image!), 90, 60),
      await pixel(bytes, 90, 60),
    );
    expect(c.state.document.boards.single.parts.last.svg, 'unchanged');
    final before = c.state.document.encode();
    repo.fail = true;
    await c.setCutout('b', 'a', [dot]);
    expect(c.state.document.encode(), before);
  });
}
