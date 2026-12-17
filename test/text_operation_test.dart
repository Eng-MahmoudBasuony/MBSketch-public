import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:mbsketch/core/rendering/letter_strokes.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/text_editing/domain/use_cases/text_operation.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

class PendingTextArtwork extends ArtworkStore {
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<Artwork> load(Graphic graphic) async {
    final artwork = await super.load(graphic);
    if (graphic.text == 'Edited نص') {
      if (!started.isCompleted) started.complete();
      await release.future;
    }
    return artwork;
  }
}

class FailingTextArtwork extends ArtworkStore {
  bool fail = true;
  @override
  Future<Artwork> load(Graphic graphic) {
    if (fail) {
      return Future.error(const FormatException('Text compilation failed'));
    }
    return super.load(graphic);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late Graphic original;
  late TextOperationTarget target;
  bool open = true;
  void setup({bool editing = true, ArtworkStore? store}) {
    open = true;
    art = store ?? ArtworkStore();
    original = Graphic(
      id: 'text',
      text: 'Original نص',
      x: 42,
      y: 17,
      width: 281,
      height: 76,
      delay: 2,
      duration: 4,
      rotation: 13,
      languageFonts: const TextLanguageFonts(enabled: true),
    );
    editor = EditorCubit(
      art,
      project: DoodleProject(
        id: 'project',
        scenes: [
          Scene(
            id: 'one',
            graphics: [
              original,
              Graphic(id: 'other', text: 'Other'),
            ],
          ),
          Scene(
            id: 'two',
            graphics: [original.copyWith(text: 'Different scene')],
          ),
        ],
      ),
    );
    target = TextOperationTarget(editor, editing ? original : null, () => open);
    addTearDown(() async {
      await target.dispose();
      if (!editor.isClosed) await editor.close();
      await art.dispose();
    });
  }

  Graphic result() => original.copyWith(text: 'Edited نص', name: 'Edited نص');
  Future<TextOperationResult> run([Graphic? value]) =>
      TextOperation(art, editor).run(value ?? result(), target);

  test('changing a guided face fits once, respects the next line and undoes in one step', () async {
    final store = ArtworkStore();
    final line = Graphic(
      text: 'flutter',
      width: 300,
      height: 15,
      fontSize: 28,
      delay: .4,
      duration: .55,
      sourceJson: const {writingKey: latinGuide},
    );
    final scene = Scene(
      graphics: [
        line,
        Graphic(text: 'below', y: 32),
      ],
    );
    final owner = EditorCubit(store, project: DoodleProject(scenes: [scene]));
    final edit = TextOperationTarget(owner, line, () => true);
    addTearDown(() async {
      await edit.dispose();
      await owner.close();
      await store.dispose();
    });
    final bytes = await rootBundle.load('assets/fonts/Kalam-Bold.ttf');
    final changed = line.copyWith(
      font: 'Kalam',
      fontData: base64Encode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      ),
    );
    final result = await TextOperation(store, owner).run(changed, edit);
    expect(result.status, TextOperationStatus.applied);
    final fitted = owner.state.scene.graphics.first;
    expect(fitted.height, 25);
    expect(fitted.width, line.width);
    expect(fitted.delay, line.delay);
    expect(fitted.duration, line.duration);
    final art = await store.load(fitted);
    expect(fitWritingSize(fitted, art, scene, 540), same(fitted));
    expect(fitWritingSize(changed, art, scene, 18).height, 18);
    final plain = changed.copyWith(sourceJson: {});
    expect(
      fitWritingSize(plain, await store.load(plain), scene, 540),
      same(plain),
    );
    owner.undo();
    expect(owner.state.scene.graphics.first.height, line.height);
    expect(owner.state.scene.graphics.first.fontData, isNull);
    owner.redo();
    expect(owner.state.scene.graphics.first.height, 25);
    expect(
      DoodleProject.decode(owner.state.project.encode())
          .scenes
          .single
          .graphics
          .first
          .height,
      25,
    );
  });
  test(
    'large embedded font and rich runs retain values without payload copies',
    () async {
      final data = base64Encode(Uint8List(12 * 1024 * 1024));
      final equalData = String.fromCharCodes(data.codeUnits);
      expect(identical(data, equalData), isFalse);
      final rich = Graphic(
        id: 'rich',
        text: List.filled(4000, 'حزم Packages ').join(),
        fontData: data,
        languageFonts: TextLanguageFonts(
          enabled: true,
          arabic: TextFontFace(name: 'QA', data: data),
        ),
        formatRuns: [
          for (var i = 0; i < 2000; i++)
            TextFormatRun(start: i * 2, length: 2, bold: i.isEven),
        ],
      );
      final json = rich.toJson();
      expect(identical(json['FlutterFontData'], data), isTrue);
      expect(
        identical(
          ((json['FlutterLanguageFonts'] as Map)['arabic'] as Map)['data'],
          data,
        ),
        isTrue,
      );
      expect(identical(json['FormatRuns'], rich.formatRuns), isFalse);
      final current = rich.copyWith(
        fontData: equalData,
        languageFonts: TextLanguageFonts(
          enabled: true,
          arabic: TextFontFace(name: 'QA', data: equalData),
        ),
        formatRuns: [
          for (final r in rich.formatRuns)
            TextFormatRun(start: r.start, length: r.length, bold: r.bold),
        ],
      );
      final store = ArtworkStore();
      final cubit = EditorCubit(
        store,
        project: DoodleProject(
          scenes: [
            Scene(graphics: [current]),
          ],
        ),
      );
      final request = TextOperationTarget(cubit, rich, () => true);
      try {
        expect(request.status, TextTargetStatus.valid);
        final changed = TextOperationTarget(
          cubit,
          rich.copyWith(
            formatRuns: [
              ...rich.formatRuns.take(1999),
              const TextFormatRun(start: 3998, length: 2, italic: true),
            ],
          ),
          () => true,
        );
        try {
          expect(changed.status, TextTargetStatus.conflict);
        } finally {
          await changed.dispose();
        }
      } finally {
        await request.dispose();
        await cubit.close();
        await store.dispose();
      }
    },
  );

  test('target validity is distinct from a completed application', () async {
    setup();
    expect(target.status, TextTargetStatus.valid);
    expect(editor.canUndo, isFalse);
    expect((await run()).status, TextOperationStatus.applied);
    expect(target.status, TextTargetStatus.conflict);
    await target.dispose();
    expect(target.status, TextTargetStatus.stale);
  });

  Future<void> flush() async {
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }

  test(
    'edit preserves ID, fonts, geometry, timing and one undo/redo step',
    () async {
      setup();
      final before = editor.state.project;
      final submitted = result();
      expect((await run(submitted)).status, TextOperationStatus.applied);
      expect(editor.state.scene.graphics.first.toJson(), submitted.toJson());
      editor.undo();
      expect(editor.state.project, same(before));
      expect(editor.canUndo, false);
      editor.redo();
      expect(editor.state.scene.graphics.first, same(submitted));
    },
  );
  test('new text gets measured bounds, selection and one undo step', () async {
    setup(editing: false);
    final before = editor.state.project;
    final submitted = Graphic(text: 'New جديد', fontSize: 20);
    expect((await run(submitted)).status, TextOperationStatus.applied);
    final added = editor.state.scene.graphics.last;
    expect(added.id, submitted.id);
    expect(added.sourceJson[writingKey], automaticGuide);
    expect(added.height, inInclusiveRange(20, 40));
    expect(added.width, isNot(100));
    expect(editor.state.selection, {submitted.id});
    editor.undo();
    expect(editor.state.project, same(before));
    editor.redo();
    expect(editor.state.scene.graphics.last, same(added));
  });

  for (final value in [
    'Flutter 3.0!',
    'أهلاً بالعالم',
    'حزم Packages 123',
    'سعر ١٢٣',
    'Flutter\nاختبار',
    'Hello, world!',
    'office',
    'off and offline',
    'إزّاي Flutter بيقرأ ملفّ pubspec.yaml؟',
  ]) {
    test('new writing survives reopen: $value', () async {
      setup(editing: false);
      final draft = Graphic(
        text: value,
        fontSize: 20,
        delay: .15,
        duration: .55,
      );
      await run(draft);
      final saved = DoodleProject.decode(editor.state.project.encode())
          .scenes
          .first
          .graphics
          .last;
      final compiled = await art.load(saved);
      expect(compiled.warnings, isEmpty);
      expect(compiled.writing, isNotNull);
      expect(saved.width, lessThanOrEqualTo(960.001));
      expect(saved.duration, draft.duration);
      expect(saved.delay, draft.delay);
      expect((await art.load(draft)).writing, isNull);
      expect(compiled.size, (await art.load(draft)).size);
      expect(
        saved.width / saved.height,
        closeTo(compiled.size.aspectRatio, .001),
      );
    });
  }
  test('editing an unmarked layer never enables the new guide', () async {
    setup();
    await run(original.copyWith(text: 'New text', rotation: 0));
    final legacy = editor.state.scene.graphics.first;
    expect(legacy.sourceJson.containsKey(writingKey), isFalse);
    expect((await art.load(legacy)).writing, isNull);
    expect(legacy.rect, original.rect);
  });
  test('unsupported formatting keeps original artwork and box', () async {
    setup(editing: false);
    final draft = Graphic(text: 'Text', strike: true);
    await run(draft);
    expect(editor.state.scene.graphics.last, same(draft));
  });
  test('cancel does not compile or change project/history', () async {
    setup();
    final before = editor.state.project;
    expect(
      (await TextOperation(art, editor).run(null, target)).status,
      TextOperationStatus.cancelled,
    );
    expect(editor.state.project, same(before));
    expect(editor.canUndo, false);
  });
  test('unchanged apply keeps existing one-step history policy', () async {
    setup();
    expect((await run(original)).status, TextOperationStatus.applied);
    expect(editor.canUndo, true);
  });
  for (final phase in ['dialog', 'artwork']) {
    for (final change in [
      'project',
      'scene',
      'leave-return',
      'delete',
      'content',
      'geometry',
      'close',
      'editor-close',
    ]) {
      test(
        '$phase pending result rejects $change without altering newer state',
        () async {
          final store = PendingTextArtwork();
          setup(store: store);
          Future<TextOperationResult>? pending;
          if (phase == 'artwork') {
            pending = run();
            await store.started.future;
          }
          switch (change) {
            case 'project':
              editor.load(
                DoodleProject(
                  id: 'new',
                  scenes: [
                    Scene(id: 'one', graphics: [original]),
                  ],
                ),
              );
            case 'scene':
              editor.selectScene(1);
            case 'leave-return':
              editor.selectScene(1);
              editor.selectScene(0);
            case 'delete':
              editor.select(original.id);
              editor.deleteSelection();
            case 'content':
              editor.updateGraphic(original.copyWith(text: 'Newer result'));
            case 'geometry':
              editor.updateGraphic(original.copyWith(x: 100));
            case 'close':
              open = false;
            case 'editor-close':
              await editor.close();
          }
          await flush();
          final before = editor.state.project;
          store.release.complete();
          final outcome = await (pending ?? run());
          expect(
            outcome.status,
            ['delete', 'content', 'geometry'].contains(change)
                ? TextOperationStatus.conflict
                : TextOperationStatus.stale,
          );
          expect(editor.state.project, same(before));
        },
      );
    }
  }
  for (final change in [
    'selection',
    'other-element',
    'scene-reorder',
    'same-values-reload',
    'edit-undo',
  ]) {
    test('allows legitimate $change during compilation', () async {
      final store = PendingTextArtwork();
      setup(store: store);
      final pending = run();
      await store.started.future;
      switch (change) {
        case 'selection':
          editor.select('other');
        case 'other-element':
          editor.updateGraphic(
            editor.state.scene.graphics.last.copyWith(text: 'Updated other'),
          );
        case 'scene-reorder':
          editor.change(
            editor.state.project.copyWith(
              scenes: editor.state.project.scenes.reversed.toList(),
            ),
            sceneIndex: 1,
          );
        case 'same-values-reload':
          editor.load(DoodleProject.decode(editor.state.project.encode()));
        case 'edit-undo':
          editor.updateGraphic(original.copyWith(text: 'Temporary'));
          editor.undo();
      }
      await flush();
      store.release.complete();
      expect((await pending).status, TextOperationStatus.applied);
      expect(editor.state.scene.graphics.first.text, 'Edited نص');
      if (change == 'other-element') {
        expect(editor.state.scene.graphics.last.text, 'Updated other');
      }
    });
  }
  test('two edits cannot silently replace a newer text result', () async {
    setup();
    final second = TextOperationTarget(editor, original, () => open);
    addTearDown(second.dispose);
    expect((await run()).status, TextOperationStatus.applied);
    final before = editor.state.project;
    expect(
      (await TextOperation(
        art,
        editor,
      ).run(original.copyWith(text: 'Older result'), second)).status,
      TextOperationStatus.conflict,
    );
    expect(editor.state.project, same(before));
  });
  test('disposed target does not mutate or emit warnings', () async {
    setup();
    await target.dispose();
    expect((await run()).status, TextOperationStatus.stale);
  });
  test('compile failure leaves history unchanged and retry succeeds', () async {
    final store = FailingTextArtwork();
    setup(store: store);
    final before = editor.state.project;
    await expectLater(run(), throwsA(isA<FormatException>()));
    expect(editor.state.project, same(before));
    expect(editor.canUndo, false);
    store.fail = false;
    expect((await run()).status, TextOperationStatus.applied);
  });
  test('independent creation requests both apply', () async {
    setup(editing: false);
    final second = TextOperationTarget(editor, null, () => open);
    addTearDown(second.dispose);
    await Future.wait([
      run(Graphic(text: 'One واحد')),
      TextOperation(art, editor).run(Graphic(text: 'Two اثنان'), second),
    ]);
    expect(editor.state.scene.graphics.length, 4);
    editor.undo();
    expect(editor.state.scene.graphics.length, 3);
    editor.undo();
    expect(editor.state.scene.graphics.length, 2);
  });
  test(
    'warning contents and shared-cache ownership remain with store',
    () async {
      setup();
      final submitted = result();
      final compiled = await art.load(submitted);
      final outcome = await run(submitted);
      expect(outcome.warnings, compiled.warnings);
      expect(() => outcome.warnings.add('change'), throwsUnsupportedError);
      expect(await art.load(submitted), same(compiled));
      await target.dispose();
      expect(await art.load(submitted), same(compiled));
    },
  );
}
