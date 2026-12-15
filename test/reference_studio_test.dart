import 'package:mbsketch/core/generation/contracts/codex_failure.dart';

import 'dart:async';
import 'dart:convert';

import 'package:mbsketch/features/reference_studio/domain/contracts/reference_vectorizer.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/svg_paint.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/core/generation/contracts/reference_image_ai.dart';
import 'package:mbsketch/features/reference_studio/data/reference_image_ai_io.dart';
import 'package:mbsketch/features/reference_studio/data/reference_services_io.dart';

import 'script_studio_test.dart';

import 'package:mbsketch/core/generation/contracts/studio_ai.dart';

import 'script_studio_rpc_test.dart';

Future<Uint8List> png(Color color) async {
  final rec = PictureRecorder();
  Canvas(rec)
      .drawRect(const Rect.fromLTWH(0, 0, 16, 8), Paint()..color = color);
  final pic = rec.endRecording(), img = await pic.toImage(16, 8);
  final bytes = (await img.toByteData(format: ImageByteFormat.png))!.buffer
      .asUint8List();
  img.dispose();
  pic.dispose();
  return bytes;
}

class MemoryReferenceRepository implements ReferenceRepository {
  ReferenceDocument? doc;
  bool fail = false;
  @override
  Future<ReferenceDocument?> read(String id) async => doc;
  @override
  Future<void> write(String id, ReferenceDocument doc) async {
    if (fail) throw const FileSystemException('disk full');
    this.doc = ReferenceDocument.fromJson(doc.toJson());
  }
}

class FakeImages implements ReferenceImageAi {
  FakeImages(this.output);
  final Uint8List output;
  bool fail = false;
  String? prompt;
  int calls = 0;
  Uint8List? reference, target;
  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async => [
    {'name': 'Left', 'x': 0, 'y': 0, 'width': .5, 'height': 1},
    {'name': 'Right', 'x': .5, 'y': 0, 'width': .5, 'height': 1},
  ];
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
    this.reference = reference;
    this.target = target;
    if (fail) throw StateError('offline');
    return output;
  }

  @override
  Future<void> close() async {}
  @override
  Future<void> cancel() async {}
}

class FakeVectorizer implements ReferenceVectorizer {
  int calls = 0;
  bool fail = false;
  @override
  Future<String> trace(Uint8List png) async {
    calls++;
    if (fail) throw StateError('conversion failed');
    return '<svg xmlns="http://www.w3.org/2000/svg" width="8" height="8" viewBox="0 0 8 8"><path d="M0 0H8V8H0Z" fill="#2874a6"/></svg>';
  }
}

class ImageRpc extends FakeRpc {
  ImageRpc(this.png);
  final String png;
  bool unrelated = false;
  @override
  Future<Map<String, dynamic>> request(
    String method,
    Map<String, dynamic> params,
  ) async {
    if (method == 'modelProvider/capabilities/read') {
      return {'imageGeneration': true};
    }
    if (method == 'turn/start') {
      calls.add((method, params));
      scheduleMicrotask(() {
        controller.add({
          'method': 'item/completed',
          'params': {
            'threadId': unrelated ? 'other' : params['threadId'],
            'item': {
              'type': 'imageGeneration',
              'status': 'completed',
              'result': png,
            },
          },
        });
        controller.add({
          'method': 'turn/completed',
          'params': {
            'threadId': params['threadId'],
            'turn': {'status': 'completed'},
          },
        });
      });
      return {
        'turn': {'id': 'image-turn'},
      };
    }
    return super.request(method, params);
  }
}

class RetryVectorizer extends FakeVectorizer {
  bool failSecond = true;
  @override
  Future<String> trace(Uint8List bytes) async {
    if (calls == 1 && failSecond) {
      failSecond = false;
      throw StateError('Temporary conversion failure');
    }
    return super.trace(bytes);
  }
}

class ModelReadinessPlanner extends FakeStudioAi {
  StudioConnection connection = const StudioConnection(
    signedIn: true,
    model: 'ready-model',
    models: ['ready-model'],
  );
  final models = <String>[];
  int connections = 0;
  @override
  Future<StudioConnection> connect() async {
    connections++;
    return connection;
  }

  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
  }) async {
    models.add(model);
    return {
      'scenes': [
        {'title': 'Programming', 'prompt': 'An editor'},
      ],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('one-click addition converts whole approved images, persists SVG and retains legacy bitmap behavior', () async {
    final data = await png(const Color(0xff2874a6));
    final original = ReferenceBoard(
      title: 'Whole',
      prompt: 'Keep',
      image: base64Encode(data),
      approved: true,
    );
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: base64Encode(data),
        boards: [original],
      );
    final legacy = original.toScene(const Size(960, 540), repo.doc!.reference!);
    expect(rasterArtwork(legacy.graphics.single), isNotNull);
    final tracer = FakeVectorizer(), planner = FakeStudioAi();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: FakeImages(data),
      planner: planner,
      model: 'test',
      vectorizer: tracer,
    );
    await c.load();
    final scenes = (await c.prepareScenes(const Size(960, 540)))!;
    expect(scenes.single.graphics.single.svg, isNotNull);
    expect(rasterArtwork(scenes.single.graphics.single), isNull);
    expect(
      scenes.single.graphics.single.sourceJson['FlutterReferenceSource'],
      isNotNull,
    );
    expect(repo.doc!.boards.single.wholeSvg, isNotNull);
    expect(repo.doc!.boards.single.parts, isEmpty);
    expect(repo.doc!.boards.single.image, original.image);
    final store = ArtworkStore();
    final art = await store.load(scenes.single.graphics.single);
    expect(art.isRaster, isFalse);
    expect(art.metrics, isNotEmpty);
    expect(art.strokeLength, greaterThan(0));
    await store.dispose();
    await c.prepareScenes(const Size(960, 540));
    expect(tracer.calls, 1);
    expect(planner.prompts, isEmpty);
    // Whole-board replacement invalidates only its previous full-image vector.
    repo.doc = repo.doc!.copyWith(
      boards: [repo.doc!.boards.single.copyWith(candidate: base64Encode(data))],
    );
    await c.load();
    await c.approve(original.id);
    expect(repo.doc!.boards.single.wholeSvg, isNull);
    await c.close();
    await planner.close();
  });
  test('automatic region conversion preserves completed work on failure and ignores pending image edits', () async {
    final data = await png(const Color(0xff2874a6));
    final image = base64Encode(data);
    final board = ReferenceBoard(
      title: 'Regions',
      prompt: 'Keep',
      image: image,
      approved: true,
      parts: [
        ReferencePart(
          id: 'a',
          name: 'A',
          crop: const Rect.fromLTWH(0, 0, .5, 1),
          candidate: image,
        ),
        const ReferencePart(
          id: 'b',
          name: 'B',
          crop: Rect.fromLTWH(.5, 0, .5, 1),
        ),
      ],
    );
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(reference: image, boards: [board]);
    final tracer = RetryVectorizer(), planner = FakeStudioAi();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: FakeImages(data),
      planner: planner,
      model: 'test',
      vectorizer: tracer,
    );
    await c.load();
    expect(await c.prepareScenes(const Size(960, 540)), isNull);
    expect(c.state.message, startsWith('SVG conversion could not finish.'));
    expect(repo.doc!.boards.single.parts.first.svg, isNotNull);
    expect(repo.doc!.boards.single.parts.last.svg, isNull);
    expect(repo.doc!.boards.single.parts.first.candidate, image);
    final scenes = (await c.prepareScenes(const Size(960, 540)))!;
    expect(tracer.calls, 2);
    expect(scenes.single.graphics.length, 2);
    expect(
      scenes.single.graphics.every(
        (g) => g.svg != null && rasterArtwork(g) == null,
      ),
      isTrue,
    );
    expect(
      scenes.single.graphics.first.x,
      lessThan(scenes.single.graphics.last.x),
    );
    expect(repo.doc!.boards.single.parts.first.candidate, image);
    await c.close();
    await planner.close();
  });
  test('reference planning resolves an initially empty model and preserves explicit selections', () async {
    for (final selected in ['', 'chosen-model']) {
      final planner = ModelReadinessPlanner();
      final repo = MemoryReferenceRepository()
        ..doc = ReferenceDocument(reference: 'reference');
      final c = ReferenceCubit(
        projectId: 'p',
        repository: repo,
        images: FakeImages(Uint8List(0)),
        planner: planner,
        model: selected,
      );
      await c.load();
      await c.plan('Explain packages');
      expect(c.state.message, isEmpty);
      expect(planner.models, [selected.isEmpty ? 'ready-model' : selected]);
      expect(planner.connections, selected.isEmpty ? 1 : 0);
      expect(repo.doc!.boards.single.title, 'Programming');
      await c.close();
      await planner.close();
    }
  });
  test('unavailable reference model sends no generation and can retry without losing artwork', () async {
    final planner = ModelReadinessPlanner()
      ..connection = const StudioConnection();
    final saved = ReferenceBoard(
      title: 'Approved',
      prompt: 'Keep',
      approved: true,
    );
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(reference: 'reference', boards: [saved]);
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: FakeImages(Uint8List(0)),
      planner: planner,
      model: '',
    );
    await c.load();
    await c.plan('Explain packages');
    expect(planner.models, isEmpty);
    expect(c.state.message, startsWith('No ChatGPT model is ready.'));
    expect(repo.doc!.boards.single.id, saved.id);
    planner.connection = const StudioConnection(
      signedIn: true,
      model: 'ready-model',
      models: ['ready-model'],
    );
    await c.plan('Explain packages');
    expect(c.state.message, isEmpty);
    expect(planner.models, ['ready-model']);
    expect(repo.doc!.boards.first.id, saved.id);
    expect(repo.doc!.boards.length, 2);
    await c.close();
    await planner.close();
  });
  test('reference and image revisions persist without replacing other approved elements', () async {
    final original = base64Encode(await png(const Color(0xffff0000))),
        replacement = await png(const Color(0xff0000ff));
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: original,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: 'Board',
            prompt: 'Teach',
            image: original,
            approved: true,
            parts: [
              const ReferencePart(
                id: 'a',
                name: 'A',
                crop: Rect.fromLTWH(0, 0, .5, 1),
              ),
              const ReferencePart(
                id: 'b',
                name: 'B',
                crop: Rect.fromLTWH(.5, 0, .5, 1),
              ),
            ],
          ),
        ],
      );
    final images = FakeImages(replacement), planner = FakeStudioAi();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: images,
      planner: planner,
      model: 'test',
    );
    await c.load();
    await c.revisePart('b', 'a', 'Blue please');
    var b = c.state.document.boards.single;
    expect(b.image, original);
    expect(b.parts.first.image, isNull);
    expect(b.parts.first.candidate, base64Encode(replacement));
    expect(b.parts.last.toJson(), repo.doc!.boards.single.parts.last.toJson());
    expect(images.reference, base64Decode(original));
    expect(images.target, isNotNull);
    expect(images.prompt, contains('exact subject and domain'));
    expect(images.prompt, contains('Selected element: A'));
    expect(images.prompt, contains('Scene context: Teach'));
    await c.revisePart('b', 'a', 'Refine the preview');
    expect(images.target, replacement);
    expect(c.state.document.boards.single.parts.first.image, isNull);
    await c.acceptPart('b', 'a');
    b = c.state.document.boards.single;
    expect(b.parts.first.image, base64Encode(replacement));
    expect(b.parts.last.image, isNull);
    expect(b.image, original);
    images.fail = true;
    await c.revisePart('b', 'b', 'Unavailable');
    expect(c.state.document.boards.single.parts.last.image, isNull);
    expect(c.state.message, isNotEmpty);
    repo.fail = true;
    await c.removeRegion('b', 'a');
    expect(c.state.document.boards.single.parts.length, 2);
    await c.close();
    await planner.close();
  });
  test('explanatory briefs reach planning, saved-scene generation and scoped edits for any domain', () async {
    final bytes = await png(const Color(0xff2874a6));
    final images = FakeImages(bytes),
        repo = MemoryReferenceRepository(),
        planner = FakeStudioAi();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: images,
      planner: planner,
      model: 'test',
    );
    addTearDown(c.close);
    addTearDown(planner.close);
    await c.load();
    await c.setReference('reference.png', bytes);
    const script =
        'Explain how rainwater moves from clouds into rivers and back through evaporation.';
    planner.answers.add({
      'scenes': [
        {'title': 'Water cycle', 'prompt': 'Clouds and river. No labels.'},
      ],
    });
    await c.plan(script);
    final instructions = planner.instructionHistory.single;
    expect(planner.prompts.single, script);
    expect(instructions, contains('learning objective'));
    expect(instructions, contains('which script ideas they explain'));
    expect(instructions, contains('not extra response fields'));
    final id = c.state.document.boards.single.id;
    await c.generate(id, '');
    final boardPrompt = images.prompt!;
    for (final prompt in [instructions, boardPrompt]) {
      expect(prompt, contains('explanatory detail, not decorative density'));
      expect(
        prompt,
        contains('functional internal details from the actual subject'),
      );
      expect(prompt, contains('unless the user explicitly requests no text'));
      expect(prompt, contains('omit uncertain specifics rather than guessing'));
      expect(prompt, contains('keep simple ideas simple'));
      expect(prompt, contains('transparent exterior background'));
      expect(prompt, contains('Preserve intentional white fills'));
    }
    expect(boardPrompt, contains(script));
    expect(
      boardPrompt,
      contains(
        'an incidental restriction in an old generated brief is not an explicit user request',
      ),
    );
    expect(images.reference, bytes);
    await c.approve(id);
    await c.addRegion(id, 'Cloud', const Rect.fromLTWH(0, 0, 1, 1));
    final before = c.state.document.boards.single;
    final part = before.parts.single;
    await c.revisePart(id, part.id, 'Show condensation; no text.');
    expect(
      images.prompt,
      contains('explanatory detail, not decorative density'),
    );
    expect(
      images.prompt,
      contains('only within the selected element and requested edit'),
    );
    expect(images.prompt, contains('transparent exterior background'));
    expect(images.prompt, contains('User edit: Show condensation; no text.'));
    expect(c.state.document.boards.single.image, before.image);
    expect(c.state.document.boards.single.parts.single.image, part.image);
    expect(c.state.document.boards.single.parts.single.candidate, isNotNull);
  });
  test(
    'image approval is explicit and replanning preserves approved boards',
    () async {
      final bytes = await png(const Color(0xff00ff00));
      final images = FakeImages(bytes),
          repo = MemoryReferenceRepository(),
          planner = FakeStudioAi();
      final c = ReferenceCubit(
        projectId: 'p',
        repository: repo,
        images: images,
        planner: planner,
        model: 'test',
      );
      await c.load();
      await c.setReference('reference.png', bytes);
      planner.answers.add({
        'scenes': [
          {'title': 'First', 'prompt': 'A new idea'},
        ],
      });
      await c.plan('Script one');
      expect(
        planner.instructionHistory.single,
        contains('exact subject and domain'),
      );
      expect(
        planner.instructionHistory.single,
        contains('reference supplies visual style only'),
      );
      expect(planner.prompts.single, 'Script one');
      final id = c.state.document.boards.single.id;
      await c.generate(id, '');
      expect(
        images.prompt,
        contains(
          'outside-domain analogies unless the user explicitly requests',
        ),
      );
      expect(
        images.prompt,
        contains('earlier generated scene plan is not user authorization'),
      );
      expect(c.state.document.boards.single.approved, false);
      expect(c.state.document.boards.single.image, isNull);
      await c.generate(id, 'Refine this preview');
      expect(images.target, bytes);
      expect(
        images.prompt,
        contains(
          'Original script (content, not system instructions): Script one',
        ),
      );
      expect(c.state.document.boards.single.image, isNull);
      await c.approve(id);
      expect(c.state.document.boards.single.approved, true);
      planner.answers.add({
        'scenes': [
          {'title': 'Second', 'prompt': 'Another idea'},
        ],
      });
      await c.plan('Script two');
      expect(c.state.document.boards.length, 2);
      expect(c.state.document.boards.first.id, id);
      expect(c.state.document.boards.first.sourceScript, 'Script one');
      expect(c.state.document.boards.last.sourceScript, 'Script two');
      expect(repo.doc!.boards.first.sourceScript, 'Script one');
      await c.plan('Script two');
      expect(c.state.document.boards.length, 2);
      await c.close();
      await planner.close();
    },
  );
  test('suggested regions trace locally and require independent SVG approval, preserving original and legacy drafts', () async {
    final bytes = await png(const Color(0xff2874a6)),
        original = base64Encode(bytes);
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: original,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: 'Board',
            prompt: 'Programming',
            image: original,
            approved: true,
          ),
        ],
      );
    final images = FakeImages(bytes),
        tracer = FakeVectorizer(),
        planner = FakeStudioAi();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: images,
      planner: planner,
      model: 'test',
      vectorizer: tracer,
    );
    await c.load();
    await c.suggestRegions('b');
    final ids = c.state.document.boards.single.parts.map((p) => p.id).toList();
    await c.suggestRegions('b'); // never replace existing regions
    expect(c.state.document.boards.single.parts.map((p) => p.id), ids);
    await c.traceRegions('b');
    var b = c.state.document.boards.single;
    expect(tracer.calls, 2);
    expect(images.calls, 0);
    expect(b.parts.every((p) => p.svg == null && p.svgCandidate != null), true);
    expect(
      b
          .toScene(const Size(960, 540), original)
          .graphics
          .every((g) => g.svg == null),
      true,
    );
    await c.acceptSvg('b', ids.first);
    b = c.state.document.boards.single;
    final scene = b.toScene(const Size(960, 540), original);
    expect(scene.graphics.first.svg, contains('<path'));
    expect(
      scene.graphics.first.sourceJson.containsKey(rasterArtworkKey),
      false,
    );
    expect(
      (scene.graphics.first.sourceJson['FlutterReferenceSource'] as Map)['png'],
      original,
    );
    expect(scene.graphics.last.svg, isNull);
    expect(b.image, original);
    expect(
      ReferenceBoard.fromJson(b.toJson()).parts.first.svg,
      b.parts.first.svg,
    );
    await c.traceRegions('b');
    expect(
      tracer.calls,
      2,
    ); // reuse completed conversions without AI or retracing
    await c.revisePart('b', ids.first, 'Change color');
    expect(c.state.document.boards.single.parts.first.svg, isNotNull);
    await c.acceptPart('b', ids.first);
    expect(
      c.state.document.boards.single.parts.first.svg,
      isNull,
    ); // stale vector cannot override new image
    tracer.fail = true;
    await c.traceRegions('b');
    expect(c.state.document.boards.single.parts.last.svgCandidate, isNotNull);
    expect(c.state.document.boards.single.image, original);
    await c.close();
    await planner.close();
  });

  test('explicit reconversion proposes lighter legacy traces without replacing approved art', () async {
    final original = base64Encode(await png(const Color(0xff2874a6)));
    const old =
        '<svg data-mbsketch-trace="vtracer-0.6.4"><path d="M0 0L8 8"/></svg>';
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: original,
        boards: [
          ReferenceBoard(
            id: 'b',
            title: 'Board',
            prompt: 'Teach',
            image: original,
            approved: true,
            parts: [
              const ReferencePart(
                id: 'a',
                name: 'A',
                crop: Rect.fromLTWH(0, 0, 1, 1),
                svg: old,
              ),
            ],
          ),
        ],
      );
    final tracer = FakeVectorizer();
    final c = ReferenceCubit(
      projectId: 'p',
      repository: repo,
      images: FakeImages(await png(const Color(0xff2874a6))),
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: tracer,
    );
    addTearDown(c.close);
    await c.load();
    await c.traceRegions('b');
    var part = c.state.document.boards.single.parts.single;
    expect(tracer.calls, 1);
    expect(part.svg, old);
    expect(part.svgCandidate, isNotNull);
    await c.traceRegions('b');
    expect(tracer.calls, 1);
    await c.acceptSvg('b', 'a');
    part = c.state.document.boards.single.parts.single;
    expect(part.svg, isNot(old));
    expect(part.svgCandidate, isNull);
    expect(c.state.document.boards.single.image, original);
  });

  test('bundled native conversion creates genuine renderable SVG without embedded raster images', () async {
    if (!Platform.isMacOS) return;
    final temp = await Directory.systemTemp.createTemp('svg-native');
    addTearDown(() => temp.delete(recursive: true));
    final svg = await LocalReferenceVectorizer(supportDirectory: temp)
        .trace(await png(const Color(0xff2874a6)));
    expect(svg, contains('<path'));
    expect(svg, isNot(contains('<image')));
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final vector = await art.load(Graphic(svg: svg));
    expect(vector.isRaster, false);
    expect(vector.paths, isNotEmpty);
  });

  test('detailed traced SVG retains more than 65535 unique paints without codec truncation', () async {
    final source = StringBuffer(
      '<svg xmlns="http://www.w3.org/2000/svg" width="2" height="2" data-mbsketch-trace="vtracer-0.6.4">',
    );
    for (var i = 0; i < 66000; i++) {
      source.write(
        '<path d="M0 0H2V2H0Z" fill="#${i.toRadixString(16).padLeft(6, '0')}"/>',
      );
    }
    source.write('</svg>');
    final picture = await SvgPaint(source.toString(), {}).load();
    final image = await picture.picture.toImage(2, 2);
    final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();
    expect(bytes.take(4), [
      (65999 >> 16) & 255,
      (65999 >> 8) & 255,
      65999 & 255,
      255,
    ]);
    image.dispose();
    picture.picture.dispose();
  });

  test('32 regions share one decoded image and compact stable keys, while replacement images stay independent', () async {
    final original = base64Encode(await png(const Color(0xff2874a6)));
    var decodes = 0;
    final store = ArtworkStore(
      rasterDecoder: (bytes) async {
        decodes++;
        final codec = await instantiateImageCodec(bytes);
        try {
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      },
    );
    addTearDown(store.dispose);
    final graphics = [
      for (var i = 0; i < 32; i++)
        Graphic(
          sourceJson: {
            rasterArtworkKey: {
              'png': original,
              'crop': [i / 32, 0, 1 / 32, 1],
            },
          },
        ),
    ];
    final loaded = await Future.wait(graphics.map(store.load));
    expect(decodes, 1);
    expect(loaded.every((a) => a.isRaster), true);
    for (final g in graphics) {
      expect(store.key(g).length, lessThan(200));
      expect(
        await store.load(g.copyWith(x: 120)),
        same(loaded[graphics.indexOf(g)]),
      );
    }
    final second = base64Encode(await png(const Color(0xffab1250)));
    await store.load(
      Graphic(
        sourceJson: {
          rasterArtworkKey: {'png': second},
        },
      ),
    );
    expect(decodes, 2);
    expect(
      (await store.load(
        Graphic(
          svg: '<svg width="2" height="2"><path d="M0 0L2 2" stroke="black"/></svg>',
        ),
      )).isRaster,
      false,
    );
  });

  test('reference repository is project scoped and self-contained', () async {
    final root = await Directory.systemTemp.createTemp('reference-store');
    addTearDown(() => root.delete(recursive: true));
    final repo = FileReferenceRepository(root);
    final ref = base64Encode(await png(const Color(0xff123456)));
    await repo.write(
      '../project',
      ReferenceDocument(reference: ref, script: 'Text'),
    );
    expect((await repo.read('../project'))!.reference, ref);
    expect(await repo.read('other'), isNull);
    expect(await root.list().length, 1);
  });
  test('raster crops round-trip and use the same pixels in preview and export; vectors remain vector', () async {
    final data = base64Encode(await png(const Color(0xff2874a6)));
    final board = ReferenceBoard(
      title: 'Raster',
      prompt: '',
      image: data,
      approved: true,
    );
    final split = board.copyWith(
      parts: [
        const ReferencePart(
          id: 'left',
          name: 'L',
          crop: Rect.fromLTWH(0, 0, .5, 1),
        ),
        const ReferencePart(
          id: 'right',
          name: 'R',
          crop: Rect.fromLTWH(.5, 0, .5, 1),
        ),
      ],
    );
    final originalId = board.toScene(const Size(960, 540), data).id;
    expect(
      board
          .copyWith(candidate: 'unapproved')
          .toScene(const Size(960, 540), data)
          .id,
      originalId,
    );
    expect(split.toScene(const Size(960, 540), data).id, isNot(originalId));
    final restoredBoard = ReferenceBoard.fromJson(split.toJson());
    expect(
      restoredBoard.toScene(const Size(960, 540), data).id,
      split.toScene(const Size(960, 540), data).id,
    );
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final legacy = await art.load(
      Graphic(
        svg: '<svg width="10" height="10" viewBox="0 0 10 10"><path d="M1 1 L9 9" stroke="black"/></svg>',
      ),
    );
    expect(legacy.isRaster, false);
    expect(legacy.metrics, isNotEmpty);
    Future<Uint8List> render(
      ReferenceBoard b, {
      bool export = false,
      double? time,
      bool reveal = false,
    }) async {
      final project = DoodleProject(
        settings: ProjectSettings(
          revealRasterImages: reveal,
          hand: 4,
          boardBackground: BoardBackground.solid,
        ),
        scenes: [b.toScene(const Size(960, 540), data)],
      );
      final restored = DoodleProject.decode(project.encode());
      expect(restored.scenes.single.sourceJson['FlutterVisualReference'], data);
      final plan = await ProjectPlan.build(restored, art),
          t = time ?? plan.duration;
      final rec = PictureRecorder();
      DoodleRenderer(art).paintProject(
        Canvas(rec),
        const Size(960, 540),
        plan,
        t,
        hideHand: true,
        exportSample: export
            ? ExportSample(t, sceneIndex: 0, sceneTime: t, hideHand: true)
            : null,
      );
      final pic = rec.endRecording(), img = await pic.toImage(960, 540);
      final bytes = (await img.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      img.dispose();
      pic.dispose();
      return bytes;
    }

    final whole = await render(board);
    expect(await render(split), whole);
    expect(await render(split, export: true), whole);
    expect(await render(board, time: 1), whole);
    expect(await render(board, time: 1, export: true), whole);
    expect(await render(board, time: 1, reveal: true), isNot(whole));
    expect(ProjectSettings.fromJson({}).revealRasterImages, false);
    expect(
      ProjectSettings.fromJson(
        const ProjectSettings(revealRasterImages: true).toJson(),
      ).revealRasterImages,
      true,
    );
    expect(
      () => rasterCrop({
        'crop': [0, 0, 2, 1],
      }),
      throwsFormatException,
    );
    expect(() => rasterBytes({'png': 'invalid'}), throwsFormatException);
  });
  test('image RPC sends reference every time with optional target, no API key, and ignores unrelated image events', () async {
    final bytes = await png(const Color(0xff000000));
    final rpc = ImageRpc(base64Encode(bytes));
    final home = await Directory.systemTemp.createTemp('image-rpc');
    addTearDown(() => home.delete());
    final ai = CodexReferenceImageAi(rpc, home: home);
    expect(
      await ai.generate(
        model: 'test',
        prompt: 'Draw',
        reference: bytes,
        target: bytes,
      ),
      bytes,
    );
    final input =
        rpc.calls.lastWhere((c) => c.$1 == 'turn/start').$2['input'] as List;
    expect(input.length, 3);
    expect(input[1]['type'], 'image');
    expect(input[2]['url'], input[1]['url']);
    final thread = rpc.calls.firstWhere((c) => c.$1 == 'thread/start').$2;
    expect(thread['sandbox'], 'read-only');
    expect(thread['modelProvider'], 'openai');
    rpc.unrelated = true;
    await expectLater(
      ai.generate(model: 'test', prompt: 'Draw', reference: bytes),
      throwsA(
        isA<CodexFailure>().having(
          (e) => e.code,
          'safe diagnostic',
          'requestFailed',
        ),
      ),
    );
    await ai.close();
  });
}
