import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/features/reference_studio/presentation/artwork_completion/artwork_completion_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/processing/artwork_completion_pixels.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/domain/contracts/reference_vectorizer.dart';

class Images implements ReferenceImageAi {
  Images(this.output);
  final Uint8List output;
  Completer<Uint8List>? pending;
  String? prompt;
  int calls = 0, cancellations = 0;
  @override
  Future<bool> available() async => true;
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    calls++;
    this.prompt = prompt;
    return pending?.future ?? Future.value(output);
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async => throw StateError('No automatic splitting');
  @override
  Future<void> cancel() async {
    cancellations++;
  }

  @override
  Future<void> close() async {}
}

class Tracer implements ReferenceVectorizer {
  int calls = 0;
  bool fail = false;
  int? failAt;
  @override
  Future<String> trace(Uint8List png) async {
    calls++;
    if (fail || failAt == calls) {
      throw StateError('trace failed');
    }
    return combineLocalTrace({
      'color': '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" data-mbsketch-color-trace="pixel-boundary-v1"><path d="M8 8h8v8h-8Z" fill="blue"/></svg>',
      'pen': '<svg><path d="M8 8L16 16"/></svg>',
      'reveal': contourPaintReveal,
    });
  }
}

Future<Uint8List> png({
  bool completed = false,
  int width = 16,
  int height = 16,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 8, 16),
    Paint()
      ..color = const Color(0xffffffff)
      ..isAntiAlias = false,
  );
  canvas.drawRect(
    const Rect.fromLTWH(2, 2, 2, 8),
    Paint()
      ..color = const Color(0xff000000)
      ..isAntiAlias = false,
  );
  if (completed) {
    canvas.drawRect(
      const Rect.fromLTWH(8, 8, 8, 8),
      Paint()
        ..color = const Color(0xff3355cc)
        ..isAntiAlias = false,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    return await encodeCompletionImage(image);
  } finally {
    image.dispose();
    picture.dispose();
  }
}

Graphic reference(String id, Uint8List bytes) => Graphic(
  id: id,
  svg: combineLocalTrace({
    'color': '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" data-mbsketch-color-trace="pixel-boundary-v1"><path d="M0 0h8v16h-8Z"/></svg>',
    'pen': '<svg><path d="M0 0L8 16"/></svg>',
    'reveal': contourPaintReveal,
  }),
  x: 23,
  y: 45,
  width: 70,
  height: 80,
  rotation: .3,
  delay: .4,
  duration: 2,
  groupId: 'group',
  sourceJson: {
    'manual': 'keep',
    'FlutterReferenceSource': {
      'png': base64Encode(bytes),
      'crop': [0, 0, 1, 1],
    },
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('explicit mask preserves existing opaque and translucent pixels and intentional white fills', () {
    const width = 20, height = 10;
    final original = Uint8List(width * height * 4);
    // Dense deterministic fixture covers white fills, ink islands, fine detail
    // and partially transparent edges without asset-specific coordinates.
    for (var p = 0; p < original.length; p += 4) {
      final n = p ~/ 4;
      original.setRange(p, p + 4, switch (n % 4) {
        0 => [0, 0, 0, 0],
        1 => [255, 255, 255, 255],
        2 => [20, 20, 20, 255],
        _ => [50, 30, 10, 128],
      });
    }
    final candidate = Uint8List.fromList(List.filled(original.length, 255));
    const region = Rect.fromLTWH(.2, .2, .6, .6);
    final actual = mergeRepairPixels(
      original,
      candidate,
      width,
      height,
      region,
    );
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final p = (y * width + x) * 4;
        final permitted =
            original[p + 3] == 0 &&
            region.contains(Offset((x + .5) / width, (y + .5) / height));
        expect(
          actual.sublist(p, p + 4),
          (permitted ? candidate : original).sublist(p, p + 4),
        );
      }
    }
    expect(original.first, 0);
    expect(
      () => mergeRepairPixels(
        original,
        candidate,
        width,
        height,
        const Rect.fromLTWH(-1, 0, 1, 1),
      ),
      throwsFormatException,
    );
  });

  test('PNG roundtrip protects decoded pixels outside mask and rejects unchanged or distorted output', () async {
    final source = await png(), proposed = await png(completed: true);
    const region = Rect.fromLTWH(.5, .5, .5, .5);
    final result = await composeRepair(source, proposed, region);
    final a = await decodeCompletionImage(source),
        b = await decodeCompletionImage(result),
        proposedImage = await decodeCompletionImage(proposed);
    try {
      final rawA = (await a.toByteData(format: ImageByteFormat.rawRgba))!.buffer
          .asUint8List();
      final rawB = (await b.toByteData(format: ImageByteFormat.rawRgba))!.buffer
          .asUint8List();
      expect(
        rawB,
        mergeRepairPixels(
          rawA,
          (await proposedImage.toByteData(format: ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List(),
          16,
          16,
          region,
        ),
      );
    } finally {
      a.dispose();
      b.dispose();
      proposedImage.dispose();
    }
    await expectLater(
      composeRepair(source, source, region),
      throwsFormatException,
    );
    await expectLater(
      composeRepair(source, await png(completed: true, width: 32), region),
      throwsFormatException,
    );
  });

  test('multi-selection generates independently, requires per-element approval, resets review on mask change and retries failed trace', () async {
    final source = await png(),
        images = Images(await png(completed: true)),
        tracer = Tracer();
    final draft = ArtworkCompletionCubit(
      images: images,
      vectorizer: tracer,
      model: 'chosen-model',
    );
    addTearDown(draft.close);
    await draft.load([reference('a', source), reference('b', source)]);
    const region = Rect.fromLTWH(.5, .5, .5, .5);
    draft.setRegion(0, region);
    await draft.generate(0, 'Continue server edges');
    expect(draft.approvedArtwork(), isEmpty);
    draft.approve(0, true);
    expect(draft.approvedArtwork().keys, ['a']);
    expect(images.prompt, contains('Continue server edges'));
    draft.setRegion(0, const Rect.fromLTWH(.6, .5, .4, .5));
    expect(draft.approvedArtwork(), isEmpty);
    draft.setRegion(1, region);
    tracer.fail = true;
    await draft.generate(1, 'Complete panel');
    expect(draft.state.error, isNotNull);
    expect(draft.state.items[1].result, isNull);
    tracer.fail = false;
    await draft.generate(1, 'Complete panel');
    draft.approve(1, true);
    final replacement = draft.approvedArtwork()['b']!;
    expect(replacement.rect, draft.state.items[1].graphic.rect);
    expect(replacement.duration, 2);
    expect(replacement.sourceJson['manual'], 'keep');
  });

  test('cancel and closing ignore late AI results without losing existing reviewed items', () async {
    final images = Images(await png(completed: true))
      ..pending = Completer<Uint8List>();
    final draft = ArtworkCompletionCubit(
      images: images,
      vectorizer: Tracer(),
      model: 'm',
    );
    await draft.load([reference('a', await png())]);
    draft.setRegion(0, const Rect.fromLTWH(.5, .5, .5, .5));
    final task = draft.generate(0, 'missing');
    await Future<void>.delayed(Duration.zero);
    await draft.cancel();
    images.pending!.complete(images.output);
    await task;
    expect(draft.state.items.single.result, isNull);
    expect(images.cancellations, 1);
    await draft.close();
  });

  test(
    'marked batch isolates failures and approves only reviewed members',
    () async {
      final source = await png(), images = Images(await png(completed: true));
      final tracer = Tracer()..failAt = 1;
      final draft = ArtworkCompletionCubit(
        images: images,
        vectorizer: tracer,
        model: 'm',
      );
      addTearDown(draft.close);
      await draft.load([
        reference('a', source),
        reference('b', source),
        reference('unmarked', source),
      ]);
      draft.setRegion(0, const Rect.fromLTWH(.5, .5, .5, .5));
      draft.setRegion(1, const Rect.fromLTWH(.5, .5, .5, .5));
      draft.setGuidance(0, 'Complete the missing server corner');
      draft.setGuidance(1, 'Complete the missing panel corner');
      await draft.generateMarked();
      expect(images.calls, 2);
      expect(draft.state.busy, false);
      expect(draft.state.items.first.error, isNotNull);
      expect(draft.state.items[1].result, isNotNull);
      expect(draft.state.items.last.result, isNull);
      draft.approve(0, true);
      draft.approve(1, true);
      expect(draft.approvedArtwork().keys, ['b']);
    },
  );
  test('cut-edge replacement recomposes the cached proposal and requires new approval', () async {
    final images = Images(await png(completed: true));
    final draft = ArtworkCompletionCubit(
      images: images,
      vectorizer: Tracer(),
      model: 'm',
    );
    addTearDown(draft.close);
    await draft.load([reference('a', await png())]);
    draft.setRegion(0, const Rect.fromLTWH(0, 0, 1, 1));
    await draft.generate(0, 'Complete the missing lower corner');
    draft.approve(0, true);
    await draft.setReplaceMarkedPixels(0, true);
    expect(images.calls, 1);
    expect(draft.state.error, isNull);
    expect(draft.state.items.single.replaceMarkedPixels, true);
    expect(draft.state.items.single.approved, false);
    expect(draft.state.items.single.svg, contains('clip-path'));
    await draft.setReplaceMarkedPixels(0, false);
    expect(images.calls, 1);
    expect(draft.state.items.single.approved, false);
    expect(draft.state.items.single.svg, isNot(contains('clip-path')));
  });
  test(
    'no-op, invalid and reloaded-document batches never create history',
    () async {
      final graphic = reference('a', await png());
      final project = DoodleProject(
        scenes: [
          Scene(id: 's', graphics: [graphic]),
        ],
      );
      final editor = EditorCubit(ArtworkStore(), project: project);
      addTearDown(() async {
        await editor.close();
        await editor.artworks.dispose();
      });
      bool apply(Map<String, Graphic> replacements) =>
          editor.applyArtworkCompletion(
            source: project,
            documentEpoch: 0,
            revision: 0,
            sceneId: 's',
            replacements: replacements,
          );
      expect(apply({}), false);
      expect(apply({'a': graphic}), true);
      expect(editor.canUndo, false);
      expect(editor.state.revision, 0);
      expect(apply({'missing': graphic}), false);
      editor.load(project);
      expect(apply({'a': graphic.copyWith(svg: 'new')}), false);
      expect(editor.canUndo, false);
      await Future<void>.delayed(const Duration(milliseconds: 100));
    },
  );
  test(
    'unsupported, locked, hidden or duplicated elements reject the whole batch',
    () async {
      final original = reference('a', await png());
      final draft = ArtworkCompletionCubit(
        images: Images(await png()),
        vectorizer: Tracer(),
        model: 'm',
      );
      addTearDown(draft.close);
      for (final selection in [
        [original, Graphic(text: 'نص')],
        [original.copyWith(locked: true)],
        [original.copyWith(visible: false)],
        [original, original],
      ]) {
        await draft.load(selection);
        expect(draft.state.items, isEmpty);
        expect(draft.state.error, isNotNull);
      }
    },
  );

  test('document applies a batch once, preserves metadata and unrelated elements, Undo/Redo and rejects stale drafts', () async {
    final bytes = await png();
    final a = reference('a', bytes),
        b = reference('b', bytes),
        unrelated = Graphic(id: 'untouched', text: 'تطبيق');
    final project = DoodleProject(
      scenes: [
        Scene(id: 's', graphics: [a, b, unrelated]),
      ],
    );
    final editor = EditorCubit(ArtworkStore(), project: project);
    addTearDown(() async {
      await editor.close();
      await editor.artworks.dispose();
    });
    final next = a.copyWith(
      svg: '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path d="M0 0L16 16"/></svg>',
      x: 999,
    );
    expect(
      editor.applyArtworkCompletion(
        source: project,
        documentEpoch: 0,
        revision: 0,
        sceneId: 's',
        replacements: {
          'a': next,
          'b': next.copyWith(id: 'b'),
        },
      ),
      true,
    );
    final repaired = editor.state.project;
    expect(editor.state.scene.graphics.map((g) => g.id), [
      'a',
      'b',
      'untouched',
    ]);
    expect(editor.state.scene.graphics.first.rect, a.rect);
    expect(identical(editor.state.scene.graphics.last, unrelated), true);
    editor.undo();
    expect(identical(editor.state.project, project), true);
    editor.redo();
    expect(identical(editor.state.project, repaired), true);
    expect(
      editor.applyArtworkCompletion(
        source: project,
        documentEpoch: 0,
        revision: 0,
        sceneId: 's',
        replacements: {'a': next},
      ),
      false,
    );
    // Await asynchronous rebuilds before closing the shared artwork store.
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
}
