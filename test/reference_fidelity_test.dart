import 'dart:convert';
import 'dart:ui';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/reference_studio/application/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_color_trace.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_cutout.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_repair.dart';

import 'reference_cutout_test.dart' as cutout;
import 'reference_studio_test.dart' as helpers;
import 'script_studio_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('new traces reveal filled original paint progressively; legacy SVG keeps its stroke mode', () async {
    const color =
        '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="40"><path d="M0 0H50V40H0Z" fill="#ff0000"/><path d="M50 0H100V40H50Z" fill="#0000ff"/></svg>';
    const ink = '<svg><path d="M0 20H100"/></svg>';
    final source = combineLocalTrace({'color': color, 'pen': ink});
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final graphic = Graphic(svg: source, width: 100, height: 40, duration: 1);
    final art = await store.load(graphic);
    expect(art.revealPaint, true);
    final legacy = await store.load(
      graphic.copyWith(
        svg: source.replaceAll(
          ' data-mbsketch-reveal="$faithfulPaintReveal"',
          '',
        ),
      ),
    );
    expect(legacy.revealPaint, false);
    expect((await store.load(Graphic(svg: color))).revealPaint, false);
    final project = DoodleProject(
      settings: const ProjectSettings(showBrand: false, hand: 4),
      scenes: [
        Scene(graphics: [graphic]),
      ],
    );
    final plan = await ProjectPlan.build(project, store);
    final renderer = DoodleRenderer(store);
    Future<List<int>> render(double time, bool cached) async {
      final recorder = PictureRecorder();
      renderer.paintScene(
        Canvas(recorder),
        project.settings,
        plan.segments.single.plan,
        time,
        showHand: false,
        usePreviewCache: cached,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(100, 40);
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List()
          .toList();
      image.dispose();
      picture.dispose();
      return bytes;
    }

    for (final time in [.25, .5, .75, 1.0]) {
      final preview = await render(time, true),
          exported = await render(time, false);
      expect(preview, exported);
      final completed = await render(1, false);
      for (var x = 0; x < 100; x++) {
        final n = (20 * 100 + x) * 4;
        if (x + .5 < 100 * time) {
          expect(exported.sublist(n, n + 4), completed.sublist(n, n + 4));
        } else {
          expect(exported.sublist(n, n + 4), [255, 255, 255, 255]);
        }
      }
    }
    expect(art.paintRevealPoint(.5), const Offset(50, 20));
  });

  test('pixel-boundary texture keeps native resolution and preview/export colour at fractional scales', () async {
    final pixels = Uint8List(40 * 20 * 4);
    for (var n = 0; n < 800; n++) {
      final value = n % 7;
      pixels[n * 4] = value;
      pixels[n * 4 + 1] = value;
      pixels[n * 4 + 2] = value;
      pixels[n * 4 + 3] = 255;
    }
    final source = combineLocalTrace({
      'color': traceColorPixels({'pixels': pixels, 'width': 40, 'height': 20}),
      'pen': '<svg><path d="M0 10H40"/></svg>',
    });
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final art = await store.load(Graphic(svg: source));
    expect(art.sourcePixelPaint, true);
    expect(art.preview!.width, 40);
    expect(art.preview!.height, 20);
    Future<Uint8List> render(double scale, bool cached) async {
      final rec = PictureRecorder();
      final c = Canvas(rec)
        ..drawColor(const Color(0xffffffff), BlendMode.src)
        ..scale(scale);
      art.paint(c, usePreviewCache: cached);
      final pic = rec.endRecording();
      final image = await pic.toImage(
        (40 * scale).floor(),
        (20 * scale).floor(),
      );
      final raw = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      image.dispose();
      pic.dispose();
      return raw;
    }

    for (final scale in [.63, .95, 2.4]) {
      final preview = await render(scale, true),
          exported = await render(scale, false);
      expect(exported, orderedEquals(preview));
      for (var n = 0; n < exported.length; n += 4) {
        expect(exported[n], lessThanOrEqualTo(7));
        expect(exported[n + 3], 255);
      }
    }
  });

  test('explicit repair restores clipped source detail and preserves legacy/manual defaults', () async {
    final bytes = await cutout.fixture(), original = base64Encode(bytes);
    const clipped = [Offset.zero, Offset(.3, 0), Offset(.3, 1), Offset(0, 1)];
    final repo = helpers.MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: original,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: 'Title',
            prompt: '',
            approved: true,
            image: original,
            parts: [
              ReferencePart(
                id: 'p',
                name: 'Letters',
                crop: const Rect.fromLTWH(0, 0, 1, 1),
                image: base64Encode(
                  await isolateReferencePixels(bytes, [clipped]),
                ),
                cutoutSource: original,
                contours: [clipped],
              ),
            ],
          ),
        ],
      );
    final tracer = cutout.RecordingTracer();
    final c = ReferenceCubit(
      projectId: 'test',
      repository: repo,
      images: helpers.FakeImages(bytes),
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: tracer,
    );
    addTearDown(c.close);
    await c.load();
    expect(
      c.state.document.boards.single.parts.single.automaticContours,
      false,
    );
    await c.prepareScenes(const Size(100, 100));
    expect(await cutout.pixel(tracer.inputs.last, 50, 20), [0, 0, 0, 0]);
    await c.repairApprovedArtwork();
    expect(await c.prepareScenes(const Size(100, 100)), isNotNull);
    final part = c.state.document.boards.single.parts.single;
    expect(part.id, 'p');
    expect(part.automaticContours, true);
    expect(await cutout.pixel(tracer.inputs.last, 50, 20), [34, 68, 136, 255]);
    expect(c.state.document.boards.single.image, original);
    expect(
      ReferenceDocument.fromJson(c.state.document.toJson())
          .boards
          .single
          .parts
          .single
          .automaticContours,
      true,
    );
    final count = tracer.inputs.length;
    await c.prepareScenes(const Size(100, 100));
    expect(tracer.inputs.length, count);
    await c.setCutout('b', 'p', [clipped]);
    await c.prepareScenes(const Size(100, 100));
    expect(
      c.state.document.boards.single.parts.single.automaticContours,
      false,
    );
    expect(await cutout.pixel(tracer.inputs.last, 50, 20), [0, 0, 0, 0]);
  });

  test('repair retains independent approved element revisions and pending candidates', () async {
    final board = base64Encode(await helpers.png(const Color(0xff00ff00)));
    final revised = base64Encode(await helpers.png(const Color(0xffff0000)));
    final pending = base64Encode(await helpers.png(const Color(0xff0000ff)));
    final repo = helpers.MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: board,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: 'Board',
            prompt: '',
            approved: true,
            image: board,
            parts: [
              ReferencePart(
                id: 'p',
                name: 'Edited',
                crop: const Rect.fromLTWH(0, 0, 1, 1),
                image: revised,
                candidate: pending,
                svg: 'old',
              ),
            ],
          ),
        ],
      );
    final tracer = cutout.RecordingTracer();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: helpers.FakeImages(base64Decode(board)),
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: tracer,
    );
    addTearDown(c.close);
    await c.load();
    await c.repairApprovedArtwork();
    expect(await c.prepareScenes(const Size(100, 100)), isNotNull);
    expect(base64Encode(tracer.inputs.single), revised);
    expect(c.state.document.boards.single.parts.single.candidate, pending);
    expect(c.state.document.boards.single.image, board);
  });

  test('repair updates matching artwork without duplicating scenes or changing user timing and layout', () {
    final original = Scene(
      id: 'old',
      name: 'User name',
      holdDuration: 7,
      transitionOverride: 3,
      graphics: [
        Graphic(
          id: 'g',
          svg: 'old',
          x: 42,
          y: 17,
          width: 50,
          height: 30,
          duration: 9,
          delay: 2,
          rotation: .4,
          locked: true,
          sourceJson: {
            'FlutterReferenceSource': {'png': 'old'},
            'custom': 'preserved',
          },
        ),
        Graphic(id: 'manual', text: 'Note'),
      ],
    );
    final replacement = Scene(
      sourceJson: {referenceRepairKey: true},
      graphics: [
        Graphic(
          id: 'g',
          svg: 'new',
          sourceJson: {
            'FlutterReferenceSource': {'png': 'new'},
          },
        ),
      ],
    );
    final result = applyReferenceSceneResults([original], [replacement]);
    expect(result.length, 1);
    expect(result.single.id, 'old');
    expect(result.single.holdDuration, 7);
    expect(result.single.transitionOverride, 3);
    final expected = original.graphics.first.toJson()
      ..['SVGText'] = 'new'
      ..['FlutterReferenceSource'] = {'png': 'new'};
    expect(result.single.graphics.first.toJson(), expected);
    expect(
      identical(result.single.graphics.last, original.graphics.last),
      true,
    );
    expect(original.graphics.first.svg, 'old');
    final added = Scene(
      id: 'new',
      graphics: [Graphic(id: 'other', svg: 'new')],
    );
    expect(applyReferenceSceneResults([original], [added, added]).length, 2);
  });
}
