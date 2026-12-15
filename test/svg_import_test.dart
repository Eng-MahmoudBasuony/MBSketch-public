import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/features/image_elements/domain/use_cases/svg_import.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

import 'library_cubit_test.dart' show MemoryLibrary;

import 'package:mbsketch/features/image_elements/presentation/image_editor/svg_import_notice.dart';

const svg =
    '<svg width="500" height="200"><rect width="500" height="200" fill="black"/></svg>';
Uint8List bytes(String value) => Uint8List.fromList(utf8.encode(value));

class DelayedArtworkStore extends ArtworkStore {
  final gate = Completer<void>();
  bool waiting = false;
  @override
  Future<Artwork> load(Graphic graphic) async {
    final artwork = super.load(graphic);
    if (graphic.svg == svg && !gate.isCompleted) {
      waiting = true;
      await gate.future;
    }
    return artwork;
  }
}

class DelayedLibrary extends MemoryLibrary {
  final gate = Completer<void>();
  bool waiting = false;
  @override
  Future<void> saveLibrary(List<Graphic> values) async {
    waiting = true;
    await gate.future;
    await super.saveLibrary(values);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late MemoryLibrary repository;
  late LibraryCubit library;
  late EditorCubit editor;
  late SvgImportTarget target;
  bool open = true;
  void setup({ArtworkStore? store, MemoryLibrary? storage}) {
    open = true;
    art = store ?? ArtworkStore();
    repository = storage ?? MemoryLibrary();
    library = LibraryCubit(repository);
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'project',
        scenes: [
          Scene(id: 'one'),
          Scene(id: 'two'),
        ],
      ),
    );
    target = SvgImportTarget(editor, () => open);
    addTearDown(() async {
      await target.dispose();
      if (!editor.isClosed) await editor.close();
      if (!library.isClosed) await library.close();
      await art.dispose();
    });
  }

  Future<List<String>?> run() =>
      SvgImport(art, library, editor).run('file.svg', bytes(svg), target);
  Future<void> flush() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test('normal import retains raw content, dimensions, distinct IDs and one undo step', () async {
    setup();
    final original = editor.state.project;
    expect(await run(), isEmpty);
    expect(editor.state.scene.graphics.single.svg, svg);
    expect(editor.state.scene.graphics.single.width, 250);
    expect(editor.state.scene.graphics.single.height, 100);
    expect(
      editor.state.scene.graphics.single.id,
      isNot(library.state.graphics.single.id),
    );
    editor.undo();
    expect(editor.state.project, same(original));
    expect(editor.canUndo, false);
    editor.redo();
    expect(editor.state.scene.graphics.single.svg, svg);
  });
  test(
    'warnings retain the existing presentation message and immutable result',
    () async {
      setup();
      final warnings = await SvgImport(art, library, editor).run(
        'warning.svg',
        bytes(
          '<svg width="10" height="10"><path d="M0 0H10" fill="none" stroke="black" stroke-width="2"/></svg>',
        ),
        target,
      );
      expect(warnings, isNotNull);
      expect(warnings, isNotEmpty);
      expect(() => warnings!.clear(), throwsUnsupportedError);
      expect(
        svgImportNotice(warnings!),
        'SVG imported with its original margins to protect stroke edges.',
      );
    },
  );
  test('library-only mode retains existing behavior', () async {
    setup();
    await SvgImport(
      art,
      library,
      editor,
    ).run('file.svg', bytes(svg), target, addToScene: false);
    expect(editor.state.scene.graphics, isEmpty);
    expect(library.state.graphics.single.svg, svg);
    expect(editor.canUndo, false);
  });
  test(
    'invalid XML and UTF8 leave scene and library unchanged; retry works',
    () async {
      setup();
      for (final data in [
        bytes('<svg><'),
        Uint8List.fromList([255]),
      ]) {
        await expectLater(
          SvgImport(art, library, editor).run('bad.svg', data, target),
          throwsA(isA<Exception>()),
        );
      }
      expect(editor.state.scene.graphics, isEmpty);
      expect(library.state.graphics, isEmpty);
      await run();
      expect(library.state.graphics.length, 1);
    },
  );
  test('persistence failure is propagated without adding scene or history; retry works', () async {
    setup();
    repository.fail = true;
    await expectLater(run(), throwsStateError);
    expect(editor.state.scene.graphics, isEmpty);
    expect(editor.canUndo, false);
    expect(library.state.graphics, isEmpty);
    repository.fail = false;
    await run();
    expect(editor.state.scene.graphics.length, 1);
  });
  for (final action in [
    'project',
    'scene',
    'away-back',
    'edit',
    'selection',
    'reorder',
    'undo-edit',
    'same-identity-load',
    'close',
    'editor-close',
    'library-close',
    'close-store',
  ]) {
    test('awaiting SVG compilation: $action', () async {
      final delayed = DelayedArtworkStore();
      setup(store: delayed);
      final pending = run();
      expect(delayed.waiting, true);
      switch (action) {
        case 'project':
          editor.load(DoodleProject(id: 'other'));
        case 'scene':
          editor.selectScene(1);
        case 'away-back':
          editor.selectScene(1);
          editor.selectScene(0);
        case 'edit':
          editor.change(
            editor.state.project.copyWith(title: 'legitimate edit'),
          );
        case 'selection':
          editor.select(null);
        case 'reorder':
          editor.change(
            editor.state.project.copyWith(
              scenes: editor.state.project.scenes.reversed.toList(),
            ),
            sceneIndex: 1,
          );
        case 'undo-edit':
          editor.change(editor.state.project.copyWith(title: 'temporary edit'));
          editor.undo();
        case 'same-identity-load':
          editor.load(
            editor.state.project.copyWith(title: 'reloaded logical project'),
          );
        case 'close':
          open = false;
        case 'editor-close':
          await editor.close();
        case 'library-close':
          await library.close();
        case 'close-store':
          open = false;
          await art.dispose();
      }
      await flush();
      delayed.gate.complete();
      final warnings = await pending;
      final closed = action.endsWith('close') || action == 'close-store';
      final sameTarget = [
        'edit',
        'selection',
        'reorder',
        'undo-edit',
        'same-identity-load',
      ].contains(action);
      expect(warnings, closed ? isNull : isEmpty);
      expect(library.state.graphics.length, closed ? 0 : 1);
      expect(editor.state.scene.graphics.length, sameTarget ? 1 : 0);
      if (action == 'edit') {
        expect(editor.state.project.title, 'legitimate edit');
        editor.undo();
        expect(editor.state.project.title, 'legitimate edit');
      }
    });
  }
  for (final action in ['project', 'scene', 'close']) {
    test('awaiting library persistence: $action', () async {
      final storage = DelayedLibrary();
      setup(storage: storage);
      final pending = run();
      while (!storage.waiting) {
        await flush();
      }
      if (action == 'project') editor.load(DoodleProject(id: 'other'));
      if (action == 'scene') editor.selectScene(1);
      if (action == 'close') {
        open = false;
        await library.close();
      }
      storage.gate.complete();
      expect(await pending, action == 'close' ? isNull : isEmpty);
      expect(editor.state.scene.graphics, isEmpty);
      expect(
        repository.graphics.single.svg,
        svg,
      ); // Already-started storage is not cancelled.
    });
  }
  test('closed/disposed request does no decoding or persistence', () async {
    setup();
    await target.dispose();
    expect(
      await SvgImport(
        art,
        library,
        editor,
      ).run('bad', Uint8List.fromList([255]), target),
      isNull,
    );
    expect(library.state.graphics, isEmpty);
  });
  test(
    'concurrent repeated requests preserve independent scene and library items',
    () async {
      setup();
      final second = SvgImportTarget(editor, () => open);
      try {
        await Future.wait([
          run(),
          SvgImport(art, library, editor).run('second.svg', bytes(svg), second),
        ]);
        expect(library.state.graphics.map((g) => g.name), [
          'file.svg',
          'second.svg',
        ]);
        expect(editor.state.scene.graphics.length, 2);
        expect(editor.state.scene.graphics.map((g) => g.id).toSet().length, 2);
        editor.undo();
        expect(editor.state.scene.graphics.length, 1);
        editor.undo();
        expect(editor.state.scene.graphics, isEmpty);
      } finally {
        await second.dispose();
      }
    },
  );
}
