import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/formatted_text_controller.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/text/language_fonts.dart';
import 'package:mbsketch/features/reference_studio/domain/sessions/reference_cubit.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_document.dart';
import 'package:mbsketch/features/reference_studio/domain/reference_production.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_composer.dart';
import 'package:mbsketch/features/technical_studio/domain/composition/technical_board_production.dart';
import 'package:mbsketch/features/technical_studio/domain/technical_board.dart';
import 'package:mbsketch/features/video_director/domain/reviews/director_board_integrity.dart';

import 'reference_studio_test.dart'
    show FakeImages, FakeVectorizer, MemoryReferenceRepository, png;
import 'script_studio_test.dart' show FakeStudioAi;

class CountedImages extends FakeImages {
  CountedImages(super.output);
  bool ready = false;
  int availability = 0, regionsCount = 0;
  @override
  Future<bool> available() async {
    availability++;
    return ready;
  }

  @override
  Future<List<Map<String, dynamic>>> regions({
    required String model,
    required Uint8List image,
  }) {
    regionsCount++;
    return super.regions(model: model, image: image);
  }
}

Future<Map<String, dynamic>> fixture(String kind) async => jsonDecode(
  await File('test/fixtures/technical_boards/$kind.json').readAsString(),
) as Map<String, dynamic>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late FakeStudioAi ai;
  late CountedImages images;
  late FakeVectorizer vectorizer;
  late TechnicalBoardProduction technical;
  setUp(() async {
    art = ArtworkStore();
    ai = FakeStudioAi();
    images = CountedImages(await png(const Color(0xff2874a6)));
    vectorizer = FakeVectorizer();
    technical = TechnicalBoardProduction(ai, TechnicalBoardComposer(art));
  });
  tearDown(() async {
    await ai.close();
    await art.dispose();
  });
  Future<ReferenceProductionResult> produce(List<ReferenceBoard> boards) =>
      ReferenceProduction(
        planner: ai,
        images: images,
        vectorizer: vectorizer,
        technical: technical,
      ).produce(
        model: 'test',
        script: 'Explain these teaching steps.',
        direction: 'Approved technical style',
        reference: images.output,
        canvas: const Size(960, 540),
        active: () => true,
        progress: (_) {},
        validateNarration: (_) {},
        plannedBoards: boards,
      );
  ReferenceBoard board(String title) =>
      ReferenceBoard(title: title, prompt: title, narration: title);

  test(
    'native preparation works without any image backend, separation or tracing',
    () async {
      ai.answers.add({'visual': await fixture('code')});
      final result = await produce([board('Dart code')]);
      expect(images.availability, 0);
      expect(images.calls, 0);
      expect(images.regionsCount, 0);
      expect(vectorizer.calls, 0);
      expect(ai.prompts.length, 1);
      expect(
        result.scenes.single.graphics.any(
          (g) => g.text?.contains('String greet') == true,
        ),
        true,
      );
      final restored = ReferenceDocument.fromJson(result.document.toJson());
      final scene = restored.boards.single.toScene(
        const Size(960, 540),
        'reference',
      );
      final integrity = await DirectorBoardIntegrity(art, vectorizer).prepare(
        project: DoodleProject(),
        board: restored.boards.single,
        separated: scene,
        active: () => true,
      );
      expect(integrity.intactFallback, false);
      expect(vectorizer.calls, 0);
      expect(
        scene.graphics.map((g) => g.id),
        result.scenes.single.graphics.map((g) => g.id),
      );
      final scaled = restored.boards.single.toScene(
        const Size(1920, 1080),
        'reference',
      );
      expect(scaled.graphics[3].width, scene.graphics[3].width * 2);
      expect(scaled.graphics[3].text, scene.graphics[3].text);
      expect(scaled.graphics[3].fontData, scene.graphics[3].fontData);
    },
  );
  test(
    'mixed boards preserve the existing illustrated generation/separation path',
    () async {
      images.ready = true;
      ai.answers.addAll([
        {'visual': await fixture('file')},
        {
          'visual': {'kind': 'illustration'},
        },
      ]);
      final result = await produce([
        board('Source file'),
        board('Relationship overview'),
      ]);
      expect(result.scenes.length, 2);
      expect(ai.prompts.length, 2);
      expect(images.availability, 1);
      expect(images.calls, 1);
      expect(images.regionsCount, 1);
      expect(vectorizer.calls, 2);
      expect(result.document.boards.first.editableScene, isNotNull);
      expect(result.document.boards.last.editableScene, isNull);
      expect(result.scenes.first.graphics.any((g) => g.text != null), true);
      expect(
        result.scenes.last.graphics.every(
          (g) => g.text == null && g.svg != null,
        ),
        true,
      );
    },
  );
  test('unavailable image fallback fails clearly without inventing a native substitute', () async {
    ai.answers.add({
      'visual': {'kind': 'illustration'},
    });
    await expectLater(
      produce([board('Overview')]),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('image generation is unavailable'),
        ),
      ),
    );
    expect(images.availability, 1);
    expect(images.calls, 0);
    expect(vectorizer.calls, 0);
  });
  test(
    'layout repair is bounded and cannot escape into image lettering',
    () async {
      final oversized = await fixture('code');
      oversized['source'] = List.filled(20, 'print("long");').join('\n');
      ai.answers.addAll([
        {'visual': oversized},
        {
          'visual': {'kind': 'illustration'},
        },
      ]);
      await expectLater(
        produce([board('Code')]),
        throwsA(isA<FormatException>()),
      );
      expect(ai.prompts.length, 2);
      expect(images.availability, 0);
      expect(images.calls, 0);
    },
  );
  test('manual approval retains a native candidate and old approved draft across reload', () async {
    final repository = MemoryReferenceRepository();
    final old = ReferenceBoard(
      title: 'Saved illustration',
      prompt: 'Keep',
      image: base64Encode(images.output),
      approved: true,
      wholeSvg: '<svg/>',
    );
    repository.doc = ReferenceDocument(
      reference: base64Encode(images.output),
      technicalStyle: true,
      boards: [old, board('Dart')],
    );
    final cubit = ReferenceCubit(
      projectId: 'manual',
      repository: repository,
      images: images,
      planner: ai,
      model: 'test',
      technical: technical,
      canvas: const Size(960, 540),
    );
    try {
      await cubit.load();
      ai.answers.add({'visual': await fixture('code')});
      final id = cubit.state.document.boards.last.id;
      await cubit.generate(id, '');
      expect(cubit.state.message, isEmpty);
      expect(cubit.state.document.boards.last.editableCandidate, isNotNull);
      expect(cubit.state.document.boards.last.editableScene, isNull);
      expect(
        jsonEncode(cubit.state.document.boards.first.toJson()) ==
            jsonEncode(old.toJson()),
        true,
      );
      await cubit.load();
      await cubit.approve(id);
      final native = cubit.state.document.boards.last;
      expect(native.editableScene, isNotNull);
      expect(native.editableCandidate, isNull);
      // Preparing native and already-converted legacy boards never re-generates either.
      final scenes = await cubit.prepareScenes(const Size(960, 540));
      expect(scenes?.length, 2);
      expect(images.calls, 0);
      expect(vectorizer.calls, 0);
      expect(
        jsonEncode(cubit.state.document.boards.first.toJson()) ==
            jsonEncode(old.toJson()),
        true,
      );
    } finally {
      await cubit.close();
    }
  });
  test('late native model response cannot write a cancelled draft', () async {
    final repository = MemoryReferenceRepository()
      ..doc = ReferenceDocument(
        reference: base64Encode(images.output),
        technicalStyle: true,
        boards: [board('Code')],
      );
    var active = true;
    final cubit = ReferenceCubit(
      projectId: 'stale',
      repository: repository,
      images: images,
      planner: ai,
      model: 'test',
      technical: technical,
      isOperationCurrent: () => active,
    );
    try {
      await cubit.load();
      final before = jsonEncode(repository.doc!.toJson());
      ai.pending = Completer<Map<String, dynamic>>();
      final pending = cubit.generate(cubit.state.document.boards.single.id, '');
      await Future<void>.delayed(Duration.zero);
      active = false;
      ai.pending!.complete({'visual': await fixture('code')});
      await pending;
      expect(jsonEncode(repository.doc!.toJson()), before);
      expect(images.calls, 0);
    } finally {
      await cubit.close();
    }
  });
  test('human source is authoritative but model-authored scene fences are only direction', () async {
    final data = await fixture('code');
    ai.answers.add({'visual': data});
    await technical.generate(
      model: 'test',
      title: 'Greeting',
      narration: 'Explain a greeting',
      direction: '',
      source: 'Explain a greeting',
      brief: 'Illustrate this generated example: ```dart\nmodelOnly();\n```',
      canvas: const Size(960, 540),
      active: () => true,
    );
    expect(
      jsonDecode(ai.prompts.single).containsKey('providedSourceMaterial'),
      false,
    );
    ai.answers.addAll([
      {'visual': data},
      {'visual': data},
    ]);
    await expectLater(
      technical.generate(
        model: 'test',
        title: 'Greeting',
        narration: 'Explain a greeting',
        direction: '',
        source: 'Explain a greeting',
        brief: 'Use the file',
        providedSource: '```DART\nhumanOnly();\n```',
        canvas: const Size(960, 540),
        active: () => true,
      ),
      throwsFormatException,
    );
    expect(
      jsonDecode(ai.prompts.last)['providedSourceMaterial'],
      contains('humanOnly();'),
    );
  });
  test('provided source must remain a verbatim excerpt; colour diff comes from actual strings', () async {
    final data = await fixture('code');
    final content = TechnicalBoard.fromJson(data).content;
    expect(
      () => validateProvidedTechnicalSource(
        '```dart\n${data['source']}\n```',
        content,
      ),
      returnsNormally,
    );
    expect(
      () => validateProvidedTechnicalSource(
        '```dart\nvoid main() {}\n```',
        content,
      ),
      throwsFormatException,
    );
    final change = changedCodeIdentifier(
      'TextStyle(colour: Colors.blue)',
      'TextStyle(color: Colors.blue)',
    )!;
    expect(change.beforeLength, 6);
    expect(change.afterLength, 5);
    expect(changedCodeIdentifier('a\nb', 'x\ny'), isNull);
    expect(changedCodeIdentifier('same', 'same'), isNull);
  });
  test(
    'real project-relative path proposals repair only the unreadable note',
    () async {
      final first = await fixture('file_relative_path_long_note');
      final repaired = await fixture('file_relative_path');
      ai.answers.addAll([
        {'visual': first},
        {'visual': repaired},
      ]);
      final result = await produce([board('Local path configuration')]);
      expect(ai.prompts, hasLength(2));
      final feedback = jsonDecode(ai.prompts.last)['layoutFeedback'] as String;
      final detail = jsonDecode(feedback) as Map;
      expect(detail['content'], (first['annotations'] as List).last['label']);
      expect(
        result.scenes.single.graphics.any((g) => g.text == first['source']),
        true,
      );
      expect(
        result.scenes.single.graphics.any(
          (g) => g.text == 'my_app/pubspec.yaml',
        ),
        true,
      );
      expect(images.calls, 0);
    },
  );
  test(
    'concurrent font reads share failures then retry and cache success',
    () async {
      final board = TechnicalBoard.fromJson(await fixture('file_wide'));
      var reads = 0;
      final composer = TechnicalBoardComposer(
        art,
        readFont: (path) async {
          if (++reads == 1) throw StateError('transient font failure');
          return bundledFontBytes(path);
        },
      );
      Future<Scene> compose() =>
          composer.compose(board, const Size(960, 540), active: () => true);
      await Future.wait([
        expectLater(compose(), throwsStateError),
        expectLater(compose(), throwsStateError),
      ]);
      expect(reads, 1);
      expect((await compose()).graphics, isNotEmpty);
      expect(reads, 3);
      await compose();
      expect(reads, 3);
    },
  );

  test(
    'the rejected 52-column URL stays exact, readable, editable and reversible',
    () async {
      final data = await fixture('file_wide');
      final scene = await TechnicalBoardComposer(art).compose(
        TechnicalBoard.fromJson(data),
        const Size(960, 540),
        active: () => true,
      );
      final code = scene.graphics.singleWhere((g) => g.text == data['source']);
      final text = FormattedTextController(code);
      try {
        expect(text.text, data['source']);
      } finally {
        text.dispose();
      }
      final intrinsic = await art.load(code);
      expect(
        code.fontSize * code.width / intrinsic.size.width / 2,
        greaterThanOrEqualTo(14),
      );
      final source = DoodleProject(scenes: [Scene(name: 'Original')]);
      final editor = EditorCubit(art, project: source);
      try {
        editor.replaceScene(scene);
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        final committed = editor.state.project.encode();
        final reopened = DoodleProject.decode(committed);
        expect(
          reopened.scenes.single.graphics
              .singleWhere((g) => g.id == code.id)
              .text,
          data['source'],
        );
        editor.undo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        expect(identical(editor.state.project, source), true);
        editor.redo();
        if (editor.state.busy) await editor.stream.firstWhere((s) => !s.busy);
        expect(editor.state.project.encode() == committed, true);
      } finally {
        await editor.close();
      }
    },
  );
  test('actual canvas width governs readability and unsupported aspects fail atomically', () async {
    final board = TechnicalBoard.fromJson(await fixture('file_wide'));
    for (final size in [const Size(960, 540), const Size(1920, 1080)]) {
      final scene = await TechnicalBoardComposer(art)
          .compose(board, size, active: () => true);
      final code = scene.graphics.singleWhere(
        (g) => g.text == (board.content as FileContent).code.source,
      );
      final intrinsic = await art.load(code);
      expect(
        code.fontSize * code.width / intrinsic.size.width * 480 / size.width,
        greaterThanOrEqualTo(14),
      );
    }
    for (final size in [const Size(2560, 720), const Size(540, 960)]) {
      await expectLater(
        TechnicalBoardComposer(art).compose(board, size, active: () => true),
        throwsFormatException,
      );
    }
    final native = await TechnicalBoardComposer(art)
        .compose(board, const Size(960, 540), active: () => true);
    final saved = ReferenceBoard(
      title: board.title,
      prompt: 'Exact source',
      approved: true,
      image: base64Encode(images.output),
      editableScene: native,
    );
    final before = jsonEncode(saved.toJson());
    final restored = ReferenceBoard.fromJson(saved.toJson());
    for (final size in [const Size(2560, 720), const Size(540, 960)]) {
      expect(() => restored.toScene(size, ''), throwsFormatException);
      expect(jsonEncode(saved.toJson()) == before, true);
    }
  });
  test('repeated sdk requires a unique source quote; prose cannot become YAML artwork', () async {
    final data = await fixture('file');
    data['source'] = "environment:\n  sdk: '^3.13.2'\ndependencies:\n  flutter:\n    sdk: flutter";
    data['annotations'] = [
      {'quote': 'sdk', 'label': 'Flutter SDK source'},
    ];
    expect(() => TechnicalBoard.fromJson(data), throwsFormatException);
    data['annotations'] = [
      {'quote': 'sdk: flutter', 'label': 'Flutter SDK source'},
    ];
    expect(() => TechnicalBoard.fromJson(data), returnsNormally);
    data['source'] = 'The code cannot fit into this scene.';
    data['annotations'] = [];
    expect(() => TechnicalBoard.fromJson(data), throwsFormatException);
  });
}
