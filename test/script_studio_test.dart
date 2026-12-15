import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/script_studio/domain/sessions/studio_cubit.dart';
import 'package:mbsketch/features/script_studio/domain/studio_document.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/features/script_studio/data/studio_repository.dart';
import 'package:mbsketch/features/script_studio/data/studio_repository_io.dart';

Map<String, dynamic> elementJson({
  String concept = 'cloud-storage',
  String assetId = '',
  String kind = 'vector',
}) => {
  'concept': concept,
  'name': 'Cloud storage',
  'nameAr': 'تخزين سحابي',
  'category': 'technology',
  'tags': ['cloud', 'backup', 'سحابة', 'نسخ احتياطي'],
  'description': 'Store files in the cloud',
  'kind': kind,
  'text': kind == 'text' ? 'التخزين السحابي' : '',
  'assetId': assetId,
  'x': .1,
  'y': .15,
  'width': .35,
  'height': .4,
  'seconds': 2,
};
Map<String, dynamic> planJson({int scenes = 1, String assetId = ''}) => {
  'summary': 'Explain cloud backup',
  'scenes': List.generate(
    scenes,
    (i) => {
      'title': 'Scene $i',
      'narration': 'Back up files safely.',
      'visual': 'A cloud storage icon.',
      'elements': [elementJson(assetId: assetId)],
    },
  ),
};
Map<String, dynamic> drawingJson() => {
  'paths': [
    {
      'd': 'M10 60 C10 40 30 35 40 45 C45 15 80 20 80 45 C95 45 95 70 75 70 L25 70',
      'stroke': '#222222',
      'fill': 'none',
      'width': 2,
    },
  ],
};
StudioAsset sampleAsset() => StudioAsset.fromDrawing(
  StudioElement.fromJson(elementJson()),
  drawingJson(),
);

class MemoryStudioRepository implements StudioRepository {
  StudioDocument? draft;
  List<StudioAsset> approved = [];
  int writes = 0;
  bool failWrites = false;
  @override
  Future<List<StudioAsset>> assets() async => approved;
  @override
  Future<void> approve(StudioAsset asset) async {
    if (!approved.any((a) => a.id == asset.id)) approved.add(asset);
  }

  @override
  Future<StudioDocument?> readDraft(String projectId) async => draft;
  @override
  Future<void> saveDraft(String projectId, StudioDocument document) async {
    if (failWrites) throw const FileSystemException('disk full');
    draft = StudioDocument.fromJson(
      jsonDecode(jsonEncode(document.toJson())) as Map<String, dynamic>,
    );
    writes++;
  }

  @override
  Future<void> showLibrary() async {}
}

class FakeStudioAi implements StudioAi {
  final accountEvents = StreamController<bool>.broadcast();
  final List<Map<String, dynamic>> answers = [];
  final List<String> prompts = [];
  final List<String> instructionHistory = [];
  Completer<Map<String, dynamic>>? pending;
  bool failure = false;
  @override
  int inputTokens = 12;
  @override
  int outputTokens = 8;
  @override
  Future<StudioConnection> connect() async => const StudioConnection(
    signedIn: true,
    models: ['test-model'],
    model: 'test-model',
    email: 'artist@example.com',
    plan: 'plus',
    efforts: {
      'test-model': ['low', 'high'],
    },
    defaultEfforts: {'test-model': 'low'},
  );
  @override
  Future<void> login() async {}
  @override
  Future<void> logout() async {}
  @override
  Stream<bool> get accountChanges => accountEvents.stream;
  @override
  Future<Map<String, dynamic>> generate({
    required String instructions,
    required String prompt,
    required Map<String, dynamic> schema,
    required String model,
    String effort = '',
  }) async {
    prompts.add(prompt);
    instructionHistory.add(instructions);
    if (failure) throw Exception('connectionLost');
    if (pending != null) return pending!.future;
    return answers.removeAt(0);
  }

  @override
  Future<void> cancel() async {
    if (pending != null && !pending!.isCompleted) {
      pending!.completeError(Exception('cancelled'));
    }
  }

  @override
  Future<void> close() async {
    await accountEvents.close();
    await cancel();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('normalized bilingual search ranks meaning tags and generated paths reject external content', () {
    final asset = sampleAsset();
    expect(searchAssets([asset], 'نَسْخ إحتياطي').single.id, asset.id);
    expect(searchAssets([asset], 'weather'), isEmpty);
    expect(asset.svg, contains('fill="none"'));
    expect(
      () => StudioAsset.fromDrawing(asset.element, {
        'paths': [
          {
            'd': '<image href="https://bad"/>',
            'stroke': '#000000',
            'fill': 'none',
            'width': 2,
          },
        ],
      }),
      throwsFormatException,
    );
    expect(
      () =>
          StudioElement.fromJson({...elementJson(), 'category': '../outside'}),
      throwsFormatException,
    );
    expect(
      () => StudioElement.fromJson({...elementJson(), 'x': .9, 'width': .4}),
      throwsFormatException,
    );
    expect(
      () => StudioAsset.fromJson({...asset.toJson(), 'svg': 'changed'}),
      throwsFormatException,
    );
  });
  test('file library separates drafts, deduplicates immutable assets and persists project-specific recovery', () async {
    final dir = await Directory.systemTemp.createTemp('mbsketch-studio-test');
    addTearDown(() => dir.delete(recursive: true));
    final repo = FileStudioRepository(dir);
    final a = sampleAsset();
    await repo.approve(a);
    await repo.approve(a);
    expect((await repo.assets()).length, 1);
    final changed = drawingJson();
    (changed['paths'] as List).first['d'] = 'M10 10L90 90';
    final next = StudioAsset.fromDrawing(a.element, changed);
    final newer = StudioAsset(
      element: next.element,
      svg: next.svg,
      id: next.id,
      createdAt: '2099-01-01T00:00:00Z',
    );
    await repo.approve(newer);
    expect((await repo.assets()).first.id, newer.id);
    final doc = StudioDocument(inputScript: 'draft', inputBrief: 'audience');
    await Future.wait([
      repo.saveDraft('one', doc),
      repo.saveDraft('one', doc.copyWith(inputScript: 'latest')),
    ]);
    expect((await repo.readDraft('one'))!.inputScript, 'latest');
    expect(await repo.readDraft('two'), isNull);
    expect(
      (await dir
              .list(recursive: true)
              .where((f) => f.path.endsWith('artwork.svg'))
              .toList())
          .length,
      2,
    );
    expect(
      (await dir
              .list(recursive: true)
              .where((f) => f.path.endsWith('preview.svg'))
              .toList())
          .length,
      2,
    );
  });
  test('reuse is enforced locally without sending SVG; approval and project embedding preserve manual undo', () async {
    final repo = MemoryStudioRepository()..approved = [sampleAsset()];
    final ai = FakeStudioAi()..answers.add(planJson(scenes: 2));
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    await c.connect();
    await c.plan('Back up files safely.', '');
    expect(c.state.document.scenes.length, 2);
    expect(c.state.document.scenes.every(c.state.document.ready), isTrue);
    expect(ai.prompts.single, isNot(contains('<svg')));
    expect(c.approvedScenes(), isEmpty);
    await c.generateScene();
    expect(ai.prompts.length, 1);
    await c.approveScene();
    final original = DoodleProject(
      scenes: [
        Scene(
          name: 'Manual',
          graphics: [Graphic(text: 'Keep me')],
        ),
      ],
    );
    final editor = EditorCubit(art, project: original);
    editor.change(
      original.copyWith(scenes: [...original.scenes, ...c.approvedScenes()]),
    );
    expect(editor.state.project.scenes.first, original.scenes.first);
    final encoded = editor.state.project.encode();
    repo.approved.clear();
    final restored = DoodleProject.decode(encoded);
    expect(restored.scenes.last.graphics.single.svg, sampleAsset().svg);
    expect(
      restored.scenes.last.sourceJson['MBSketchStudio']['script'],
      'Back up files safely.',
    );
    editor.undo();
    expect(editor.state.project, original);
    editor.redo();
    expect(editor.state.project.scenes.length, 2);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await editor.close();
  });
  test('generate a repeated concept once, recover completed drafts, and do not mutate another scene on redraw', () async {
    final repo = MemoryStudioRepository();
    final ai = FakeStudioAi()
      ..answers.addAll([planJson(scenes: 2), drawingJson()]);
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    await c.connect();
    await c.plan('Back up files safely.', '');
    await c.generateScene();
    expect(ai.prompts.length, 2);
    expect(c.state.document.scenes.every(c.state.document.ready), isTrue);
    expect(repo.approved, isEmpty);
    await c.approveScene();
    final oldId = c.state.document.scenes.first.id;
    final secondSvg = c.state.document
        .assetFor(c.state.document.scenes.last.elements.single)!
        .svg;
    final changed = drawingJson();
    (changed['paths'] as List).first['d'] = 'M10 10L90 90';
    ai.answers.add(changed);
    await c.redrawElement(0, 'Use a diagonal');
    expect(c.state.document.scenes.first.id, isNot(oldId));
    expect(c.state.document.approved, isEmpty);
    expect(
      c.state.document
          .assetFor(c.state.document.scenes.last.elements.single)!
          .svg,
      secondSvg,
    );
    expect(repo.approved.single.svg, secondSvg);
    final next = StudioCubit(
      repository: repo,
      ai: FakeStudioAi(),
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    await next.load();
    expect(next.state.document.scenes.length, 2);
    expect(next.state.document.scenes.every(next.state.document.ready), isTrue);
    await next.close();
  });
  test('invalid, failed and cancelled replacements retain plan; disk errors do not claim success', () async {
    final repo = MemoryStudioRepository();
    final ai = FakeStudioAi()..answers.add(planJson());
    final art = ArtworkStore();
    final c = StudioCubit(
      repository: repo,
      ai: ai,
      projectId: 'p',
      size: const Size(960, 540),
      artworks: art,
    );
    addTearDown(() async {
      await c.close();
      await art.dispose();
    });
    await c.load();
    await c.connect();
    await c.plan('original', '');
    final previous = c.state.document;
    ai.answers.add({'scenes': []});
    await c.plan('new script', '');
    expect(repo.draft!.inputScript, 'new script');
    expect(c.state.document.scenes, previous.scenes);
    expect(c.state.document.script, previous.script);
    ai.failure = true;
    await c.generateScene();
    expect(c.state.document.scenes, previous.scenes);
    expect(c.state.document.script, previous.script);
    ai.failure = false;
    ai.pending = Completer<Map<String, dynamic>>();
    final generation = c.plan('cancelled script', '');
    await Future<void>.delayed(Duration.zero);
    await c.cancel();
    await generation;
    expect(c.state.document.scenes, previous.scenes);
    expect(c.state.document.script, previous.script);
    expect(c.state.busy, isFalse);
    repo.failWrites = true;
    final savedInput = repo.draft!.inputScript;
    await c.saveInput('unsaved', '');
    expect(repo.draft!.inputScript, savedInput);
    expect(c.state.document.scenes, previous.scenes);
    expect(c.state.document.script, previous.script);
    expect(c.state.message, isNotEmpty);
  });
}
