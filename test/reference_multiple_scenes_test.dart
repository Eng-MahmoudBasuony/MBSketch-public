import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_count.dart';

import 'reference_studio_test.dart'
    show png, FakeImages, FakeVectorizer, MemoryReferenceRepository;
import 'script_studio_test.dart' show FakeStudioAi;

class ScenePlanner extends FakeStudioAi {
  Map<String, dynamic>? lastSchema;
  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
  }) {
    lastSchema = schema;
    return super.generate(
      instructions: instructions,
      prompt: prompt,
      schema: schema,
      model: model,
      effort: effort,
    );
  }
}

void main() {
  late Uint8List bytes;
  late MemoryReferenceRepository repository;
  late ScenePlanner planner;
  late FakeImages images;
  late ReferenceCubit cubit;
  final two = {
    'scenes': [
      {'title': 'Package', 'prompt': 'Explain package structure only'},
      {
        'title': 'Dependency',
        'prompt': 'Explain the dependency relationship only',
      },
    ],
  };
  setUp(() async {
    bytes = await png(const Color(0xff2874a6));
    repository = MemoryReferenceRepository();
    planner = ScenePlanner();
    images = FakeImages(bytes);
    cubit = ReferenceCubit(
      projectId: 'p',
      repository: repository,
      images: images,
      planner: planner,
      model: 'test',
      vectorizer: FakeVectorizer(),
    );
    await cubit.setReference('Style', bytes);
  });
  tearDown(() async {
    await cubit.close();
    await planner.close();
  });

  test('Arabic and English scene counts recognize cardinal requests, not scene headings', () {
    expect(referenceSceneCount('عاوز مشهدين بس'), 2);
    expect(referenceSceneCount('عاوز ٣ مشاهد'), 3);
    expect(referenceSceneCount('Create exactly two separate scenes'), 2);
    expect(referenceSceneCount('Create 6 scenes'), 6);
    expect(
      referenceSceneCount('Scene 1: package. Scene 2: dependency.'),
      isNull,
    );
    expect(referenceSceneCount('شرح مشهد واحد'), 1);
    expect(referenceSceneCount('Explain packages'), isNull);
  });

  test('exact count is enforced by schema and validation before changing the saved draft', () async {
    await cubit.addScene('Keep this existing candidate');
    final before = cubit.state.document.toJson();
    planner.answers.add({
      'scenes': [two['scenes']!.first],
    });
    await cubit.plan('Create two scenes: package then dependency');
    expect(planner.lastSchema!['properties']['scenes']['minItems'], 2);
    expect(planner.lastSchema!['properties']['scenes']['maxItems'], 2);
    expect(cubit.state.message, contains('requested scene count'));
    expect(cubit.state.document.toJson(), before);
    expect(repository.doc!.toJson(), before);
    planner.answers.add(two);
    await cubit.plan('Create two scenes: package then dependency');
    expect(cubit.state.document.boards.map((b) => b.title), [
      'Package',
      'Dependency',
    ]);
    expect(images.calls, 0);
    expect(cubit.state.document.boards.every((b) => !b.approved), isTrue);
  });

  test('explicit count overrides prose and changed count replans the same script; legacy settings survive', () async {
    planner.answers.add(two);
    await cubit.plan('Subject', sceneCount: 2, transition: 2);
    final restored = ReferenceDocument.fromJson(repository.doc!.toJson());
    expect(restored.requestedSceneCount, 2);
    expect(restored.sceneTransition, 2);
    await cubit.plan('Subject', sceneCount: 2, transition: 1);
    expect(planner.prompts, hasLength(1));
    expect(cubit.state.document.sceneTransition, 1);
    planner.answers.add({
      'scenes': [two['scenes']!.first],
    });
    await cubit.plan('Subject', sceneCount: 1);
    expect(cubit.state.document.boards, hasLength(1));
    final legacy = ReferenceDocument.fromJson({'version': 1, 'boards': []});
    expect(legacy.requestedSceneCount, 0);
    expect(legacy.sceneTransition, 0);
    final invalid = ReferenceDocument.fromJson({
      'version': 1,
      'boards': [],
      'requestedSceneCount': 9,
      'sceneTransition': -1,
    });
    expect(invalid.requestedSceneCount, 0);
    expect(invalid.sceneTransition, 0);
  });

  test('each scene retains full image pixels and dimensions; approval and edits are independent', () async {
    planner.answers.add(two);
    await cubit.plan('Package then dependency', sceneCount: 2);
    final firstId = cubit.state.document.boards.first.id;
    final secondId = cubit.state.document.boards.last.id;
    await cubit.generate(firstId, '');
    expect(images.target, isNull);
    await cubit.approve(firstId);
    final first = cubit.state.document.boards.first.toJson();
    images.fail = true;
    await cubit.generate(secondId, '');
    expect(cubit.state.document.boards.first.toJson(), first);
    expect(cubit.state.document.boards.last.candidate, isNull);
    images.fail = false;
    await cubit.generate(secondId, '');
    expect(images.reference, bytes);
    expect(images.target, isNull);
    expect(images.prompt, contains('ONLY the selected scene'));
    expect(images.prompt, contains('highest supported resolution'));
    expect(
      images.prompt,
      contains('Scene brief: Explain the dependency relationship only'),
    );
    expect(cubit.state.document.boards.first.toJson(), first);
    expect(cubit.state.document.boards.last.approved, isFalse);
    expect((await cubit.prepareScenes(const Size(960, 540)))!, hasLength(1));
    await cubit.approve(secondId);
    final scenes = (await cubit.prepareScenes(const Size(960, 540)))!;
    expect(scenes.map((s) => s.name), ['Package', 'Dependency']);
    expect(scenes.first.transitionOverride, 3);
    expect(scenes.last.transitionOverride, 0);
    final document = cubit.state.document;
    for (var i = 0; i < 2; i++) {
      final board = document.boards[i];
      final single = board.toScene(const Size(960, 540), document.reference!);
      expect(
        scenes[i].graphics.single.toJson(),
        single.graphics.single.toJson(),
      );
      expect(base64Decode(board.image!), await cubit.normalize(bytes));
    }
    await cubit.addScene('A third independent explanation');
    expect(
      cubit.state.document.boards.take(2).map((b) => b.toJson()),
      document.boards.map((b) => b.toJson()),
    );
    expect(cubit.state.document.boards.last.candidate, isNull);
    expect(images.calls, 3);
  });

  test('prepared scenes wipe to an empty board and keep preview/export and single-scene final detail', () async {
    planner.answers.add(two);
    await cubit.plan('Two scenes', sceneCount: 2);
    for (final board in cubit.state.document.boards) {
      await cubit.generate(board.id, '');
      await cubit.approve(board.id);
    }
    final scenes = (await cubit.prepareScenes(const Size(960, 540)))!;
    final store = ArtworkStore();
    addTearDown(store.dispose);
    final project = DoodleProject(
      settings: const ProjectSettings(
        hand: 4,
        videoWidth: 160,
        videoHeight: 90,
      ),
      scenes: scenes,
    );
    final plan = await ProjectPlan.build(project, store);
    expect(plan.segments.last.transition, Transition.wipe);
    expect(plan.segments.last.transitionDuration, .6);
    final renderer = DoodleRenderer(store);
    final start = plan.segments.last.contentStart;
    final blank = await renderer.frame(plan, start, hideHand: true);
    final blankData = (await blank.toByteData())!.buffer.asUint8List();
    blank.dispose();
    expect(blankData.every((v) => v == 255), isTrue);
    final sample = exportSamples(plan).firstWhere(
      (s) => s.transitionSegmentIndex == 1 && s.transitionProgress! > .4,
    );
    final preview = await renderer.frame(plan, sample.time, hideHand: true);
    final exported = await renderer.frame(
      plan,
      sample.time,
      exportSample: sample,
    );
    expect(
      (await preview.toByteData())!.buffer.asUint8List(),
      (await exported.toByteData())!.buffer.asUint8List(),
    );
    preview.dispose();
    exported.dispose();
    final standalone = await ProjectPlan.build(
      project.copyWith(scenes: [scenes.last]),
      store,
    );
    final multi = await renderer.frame(
      plan,
      plan.segments.last.end,
      hideHand: true,
    );
    final single = await renderer.frame(
      standalone,
      standalone.segments.single.end,
      hideHand: true,
    );
    expect(
      (await multi.toByteData())!.buffer.asUint8List(),
      (await single.toByteData())!.buffer.asUint8List(),
    );
    multi.dispose();
    single.dispose();
  });
}
