import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/reference_studio/application/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_narration.dart';
import 'package:mbsketch/features/reference_studio/application/reference_production.dart';

import 'reference_studio_test.dart'
    show FakeImages, FakeVectorizer, MemoryReferenceRepository, png;
import 'script_studio_test.dart' show FakeStudioAi;

class ProductionImages extends FakeImages {
  ProductionImages(super.output);
  int closes = 0, regionCalls = 0;
  Completer<Uint8List>? pending;
  Uint8List? replacementOutput;
  Completer<void>? generationStarted;
  @override
  Future<void> close() async => closes++;
  @override
  Future<Uint8List> generate({
    required String model,
    required String prompt,
    required Uint8List reference,
    Uint8List? target,
  }) async {
    final result = await super.generate(
      model: model,
      prompt: prompt,
      reference: reference,
      target: target,
    );
    if (generationStarted?.isCompleted == false) generationStarted!.complete();
    return pending == null ? replacementOutput ?? result : pending!.future;
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) {
    regionCalls++;
    return super.regions(model: model, image: image);
  }
}

Map<String, dynamic> productionPlan() => {
  'scenes': [
    {
      'title': 'ملف المشروع',
      'prompt': 'A detailed project document',
      'firstWord': 0,
      'lastWord': 1,
    },
    {
      'title': 'Repository',
      'prompt': 'A detailed repository relationship',
      'firstWord': 2,
      'lastWord': 3,
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final words = ['ملف', 'المشروع', 'Git', 'repository'];
  test(
    'word ranges preserve every Arabic and English word in source order',
    () {
      expect(referenceNarrationSegments(productionPlan()['scenes'], words), [
        'ملف المشروع',
        'Git repository',
      ]);
    },
  );
  for (final invalid in [
    [
      {'firstWord': 1, 'lastWord': 3},
    ],
    [
      {'firstWord': 0, 'lastWord': 1},
      {'firstWord': 1, 'lastWord': 3},
    ],
    [
      {'firstWord': 0, 'lastWord': 0},
      {'firstWord': 2, 'lastWord': 3},
    ],
    [
      {'firstWord': 0, 'lastWord': 2},
    ],
    [
      {'firstWord': 0, 'lastWord': 4},
    ],
    [
      {'firstWord': 0.0, 'lastWord': 3},
    ],
  ]) {
    test(
      'rejects missing, repeated, out-of-range or invalid speech range $invalid',
      () {
        expect(
          () => referenceNarrationSegments(invalid, words),
          throwsFormatException,
        );
      },
    );
  }
  test(
    'timing validation rejects mismatched, reversed and non-finite values',
    () {
      expect(
        () => validateReferenceWordTimings(words, [
          const ReferenceWordTiming(0, 1),
        ]),
        throwsFormatException,
      );
      expect(
        () => validateReferenceWordTimings(
          ['a'],
          [const ReferenceWordTiming(1, 0)],
        ),
        throwsFormatException,
      );
      expect(
        () => validateReferenceWordTimings(
          ['a'],
          [const ReferenceWordTiming(0, double.nan)],
        ),
        throwsFormatException,
      );
    },
  );

  late Uint8List bytes;
  late ProductionImages images;
  late FakeStudioAi planner;
  late FakeVectorizer vectorizer;
  late ReferenceProduction production;
  setUp(() async {
    bytes = await png(const Color(0xff2874a6));
    images = ProductionImages(bytes);
    planner = FakeStudioAi();
    vectorizer = FakeVectorizer();
    production = ReferenceProduction(
      planner: planner,
      images: images,
      vectorizer: vectorizer,
    );
  });
  tearDown(() async {
    await planner.close();
    await images.close();
  });

  Future<ReferenceProductionResult> produce({
    bool Function()? active,
    Future<void> Function(ReferenceBoard)? onGenerated,
  }) => production.produce(
    model: 'test',
    script: words.join(' '),
    direction: 'Detailed original composition',
    reference: bytes,
    canvas: const Size(960, 540),
    words: words,
    timings: [
      for (var i = 0; i < words.length; i++)
        ReferenceWordTiming(i.toDouble(), i + .8),
    ],
    active: active ?? () => true,
    progress: (_) {},
    onGenerated: onGenerated,
    validateNarration: (_) {},
  );

  test('a new production instance reopens its isolated plan and delivered candidate without repeating either', () async {
    final drafts = MemoryReferenceRepository();
    ReferenceProduction create() => ReferenceProduction(
      planner: planner,
      images: images,
      vectorizer: vectorizer,
      generationDrafts: drafts,
      generationScope: 'own-project',
    );
    production = create();
    planner.answers.add(productionPlan());
    await expectLater(
      produce(
        onGenerated: (_) async {
          throw const FormatException('interrupted after delivered image');
        },
      ),
      throwsFormatException,
    );
    expect(images.calls, 1);
    expect(planner.prompts, hasLength(1));
    final ids = drafts.doc!.boards.map((b) => b.id).toList();
    production = create();
    final result = await produce();
    expect(result.document.boards.map((b) => b.id), ids);
    expect(images.calls, 2);
    expect(planner.prompts, hasLength(1));
    expect(result.document.boards.every((b) => b.approved), true);
  });

  test('automated and manual production share whole-board generation, separation and prepared artwork', () async {
    planner.answers.add(productionPlan());
    final result = await produce();
    expect(result.narration, ['ملف المشروع', 'Git repository']);
    expect(images.calls, 2);
    expect(images.regionCalls, 2);
    expect(images.closes, 0, reason: 'The session borrows image inference');
    expect(vectorizer.calls, 4);
    final input = jsonDecode(planner.prompts.single) as Map;
    expect(input['words'][2], {
      'index': 2,
      'text': 'Git',
      'start': 2.0,
      'end': 2.8,
    });
    expect(images.prompt, contains('ONLY the selected scene'));
    expect(images.prompt, contains('pencil texture, hatching'));
    expect(result.scenes.map((s) => s.name), ['ملف المشروع', 'Repository']);
    final before = result.document.toJson();
    final manualImages = ProductionImages(bytes);
    final manualPlanner = FakeStudioAi()..answers.add(productionPlan());
    final repository = MemoryReferenceRepository();
    final manual = ReferenceCubit(
      projectId: 'manual-studio',
      repository: repository,
      images: manualImages,
      planner: manualPlanner,
      model: 'test',
      initialReference: base64Encode(bytes),
      vectorizer: FakeVectorizer(),
    );
    try {
      await manual.load();
      await manual.plan(words.join(' '));
      for (final board in manual.state.document.boards) {
        await manual.generate(board.id, 'Detailed original composition');
        await manual.approve(board.id);
      }
      final scenes = (await manual.prepareScenes(
        const Size(960, 540),
        separateElements: true,
      ))!;
      for (var i = 0; i < scenes.length; i++) {
        for (var j = 0; j < scenes[i].graphics.length; j++) {
          final old = scenes[i].graphics[j],
              generated = result.scenes[i].graphics[j];
          expect(generated.svg, old.svg);
          expect(
            [generated.x, generated.y, generated.width, generated.height],
            [old.x, old.y, old.width, old.height],
          );
          expect(generated.id, isNot(old.id));
          expect(
            Map.of(generated.sourceJson)..remove('FlutterId'),
            Map.of(old.sourceJson)..remove('FlutterId'),
          );
        }
      }
      expect(
        result.document.toJson(),
        before,
        reason: 'Manual and automated drafts are isolated',
      );
      final restored = ReferenceDocument.fromJson(result.document.toJson());
      expect(restored.boards.map((b) => b.narration), result.narration);
      expect(
        ReferenceDocument.fromJson({'version': 1, 'boards': []}).boards,
        isEmpty,
      );
    } finally {
      await manual.close();
      await manualPlanner.close();
    }
  });

  test('invalid narration fails before image generation; a new attempt remains usable', () async {
    final invalid = productionPlan();
    invalid['scenes'][1]['firstWord'] = 1;
    planner.answers.add(invalid);
    await expectLater(produce(), throwsFormatException);
    expect(images.calls, 0);
    planner.answers.add(productionPlan());
    expect((await produce()).scenes, hasLength(2));
    expect(images.closes, 0);
  });

  test('late cancellation rejects generation and does not dispose borrowed services', () async {
    planner.answers.add(productionPlan());
    images.pending = Completer();
    var active = true;
    final work = produce(active: () => active);
    final check = expectLater(work, throwsFormatException);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    active = false;
    await production.cancel();
    images.pending!.complete(bytes);
    await check;
    expect(images.closes, 0);
    expect(images.regionCalls, 0);
  });
}
