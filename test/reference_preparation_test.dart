import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_scene_repair.dart';

import 'reference_studio_test.dart';
import 'script_studio_test.dart';

class CountingRegions extends FakeImages {
  CountingRegions(super.output);
  int regionCalls = 0;
  Completer<void>? gate;
  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) async {
    regionCalls++;
    await gate?.future;
    return super.regions(model: model, image: image);
  }
}

class InterruptedTrace extends FakeVectorizer {
  int? failAt;
  @override
  Future<String> trace(Uint8List png) async {
    this.fail = calls + 1 == failAt;
    return super.trace(png);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('batch prepares approved boards only, preserves manual parts and resumes saved conversion without duplicates', () async {
    final bytes = await png(const Color(0xff2874a6));
    final image = base64Encode(bytes);
    final images = CountingRegions(bytes);
    final tracer = InterruptedTrace()..failAt = 3;
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: image,
        sceneTransition: 3,
        boards: [
          ReferenceBoard(
            id: 'first',
            title: 'First',
            prompt: '',
            image: image,
            approved: true,
            candidate: image,
          ),
          ReferenceBoard(
            id: 'manual',
            title: 'Manual',
            prompt: '',
            image: image,
            approved: true,
            parts: [
              ReferencePart(
                id: 'kept',
                name: 'Manual part',
                crop: const Rect.fromLTWH(0, 0, 1, 1),
              ),
            ],
          ),
          ReferenceBoard(
            id: 'third',
            title: 'Third',
            prompt: '',
            image: image,
            approved: true,
          ),
          ReferenceBoard(
            id: 'unapproved',
            title: 'Pending',
            prompt: '',
            candidate: image,
          ),
        ],
      );
    final c = ReferenceCubit(
      projectId: 'test',
      repository: repo,
      images: images,
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: tracer,
    );
    addTearDown(c.close);
    await c.load();
    final stages = <ReferencePreparationProgress>[];
    final sub = c.stream.listen((s) {
      if (s.preparation != null) stages.add(s.preparation!);
    });
    addTearDown(sub.cancel);
    expect(
      await c.prepareScenes(const Size(960, 540), separateElements: true),
      isNull,
    );
    expect(images.regionCalls, 1);
    expect(repo.doc!.boards.first.parts.every((p) => p.svg != null), isTrue);
    final ids = repo.doc!.boards.first.parts.map((p) => p.id).toList();
    tracer.failAt = null;
    final result = (await c.prepareScenes(
      const Size(960, 540),
      separateElements: true,
    ))!;
    expect(result.map((s) => s.name), ['First', 'Manual', 'Third']);
    expect(result.map((s) => s.graphics.length), [2, 1, 2]);
    expect(images.regionCalls, 2);
    expect(tracer.calls, 6); // five elements plus the failed attempt
    expect(repo.doc!.boards.first.parts.map((p) => p.id), ids);
    expect(repo.doc!.boards.first.candidate, image);
    expect(repo.doc!.boards[1].parts.single.id, 'kept');
    expect(repo.doc!.boards.last.parts, isEmpty);
    expect(
      stages.any(
        (p) => p.scene == 3 && p.stage == ReferencePreparationStage.converting,
      ),
      isTrue,
    );
    final repeat = (await c.prepareScenes(
      const Size(960, 540),
      separateElements: true,
    ))!;
    expect(tracer.calls, 6);
    expect(images.regionCalls, 2);
    expect(applyReferenceSceneResults(result, repeat), hasLength(3));
    final legacy = Scene.fromJson({
      ...result.first.toJson(),
      'FlutterId': 'first-previous-revision',
      referenceBoardKey: null,
    });
    expect(applyReferenceSceneResults([legacy], [repeat.first]), [legacy]);
  });

  test('cancellation ignores late regions and can resume without replacing approved images', () async {
    final bytes = await png(const Color(0xff2874a6));
    final image = base64Encode(bytes);
    final images = CountingRegions(bytes)..gate = Completer<void>();
    final repo = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: image,
        boards: [
          ReferenceBoard(
            id: 'one',
            title: 'One',
            prompt: '',
            image: image,
            approved: true,
          ),
        ],
      );
    final c = ReferenceCubit(
      projectId: 'test',
      repository: repo,
      images: images,
      planner: FakeStudioAi(),
      model: 'test',
      vectorizer: FakeVectorizer(),
    );
    addTearDown(c.close);
    await c.load();
    final work = c.prepareScenes(const Size(960, 540), separateElements: true);
    await Future<void>.delayed(Duration.zero);
    expect(c.state.preparation!.stage, ReferencePreparationStage.separating);
    await c.cancelPreparation();
    images.gate!.complete();
    expect(await work, isNull);
    expect(c.state.busy, false);
    expect(repo.doc!.boards.single.parts, isEmpty);
    images.gate = null;
    expect(
      await c.prepareScenes(const Size(960, 540), separateElements: true),
      hasLength(1),
    );
    expect(repo.doc!.boards.single.image, image);
  });
}
