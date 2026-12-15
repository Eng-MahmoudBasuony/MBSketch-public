import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  late EditorCubit editor;
  late DoodleProject first, replacement;
  setUp(() {
    store = ArtworkStore();
    first = DoodleProject(
      id: 'first',
      scenes: [
        Scene(graphics: [Graphic(id: 'moving', x: 10)]),
      ],
    );
    replacement = DoodleProject(
      id: 'replacement',
      scenes: [
        Scene(graphics: [Graphic(id: 'moving', x: 80)]),
      ],
    );
    editor = EditorCubit(store, project: first)
      ..saved()
      ..select('moving');
  });
  tearDown(() async {
    await editor.close();
    await store.dispose();
  });
  void oldGesture({bool changed = true}) {
    editor.beginGesture();
    if (changed) editor.moveSelection(const Offset(2, 0), history: false);
  }

  test('late end followed by undo cannot restore the prior project', () {
    oldGesture();
    editor.load(replacement);
    editor.endGesture();
    editor.undo();
    expect(editor.state.project.id, replacement.id);
    expect(editor.state.project, same(replacement));
  });
  for (final changed in [false, true]) {
    for (final cancel in [false, true]) {
      test(
        'load invalidates ${changed ? "changed" : "unchanged"} gesture before late ${cancel ? "cancel" : "end"}',
        () {
          oldGesture(changed: changed);
          editor.load(replacement);
          // UI pointer cancellation calls the same endGesture; applied motion is
          // ordinarily recorded, rather than rolled back.
          editor.endGesture();
          expect(editor.canUndo, isFalse);
          expect(editor.canRedo, isFalse);
          editor.undo();
          expect(editor.state.project, same(replacement));
          expect(editor.dirty, isFalse);
        },
      );
    }
  }
  test('repeated late end preserves only new-project history and redo', () {
    oldGesture();
    editor.load(replacement);
    editor.change(replacement.copyWith(title: 'new edit'));
    editor.undo();
    editor.endGesture();
    editor.endGesture();
    expect(editor.canUndo, isFalse);
    expect(editor.canRedo, isTrue);
    editor.redo();
    expect(editor.state.project.id, replacement.id);
    expect(editor.state.project.title, 'new edit');
  });
  test('same-ID reload is also a gesture lifecycle boundary', () {
    oldGesture();
    final reloaded = first.copyWith(title: 'reloaded');
    editor.load(reloaded);
    editor.endGesture();
    expect(editor.canUndo, isFalse);
    expect(editor.state.project, same(reloaded));
  });
  test(
    'new gestures after load retain one step, cancellation and capacity',
    () {
      oldGesture();
      editor.load(replacement);
      editor.endGesture();
      editor.select('moving');
      for (var i = 0; i < 125; i++) {
        editor.beginGesture();
        editor.moveSelection(const Offset(1, 0), history: false);
        editor.moveSelection(const Offset(1, 0), history: false);
        editor.endGesture();
        editor.endGesture();
      }
      final tip = editor.state.project;
      var count = 0;
      while (editor.canUndo) {
        editor.undo();
        expect(editor.state.project.id, replacement.id);
        count++;
      }
      expect(count, 100);
      expect(editor.state.scene.graphics.single.x, 130);
      count = 0;
      while (editor.canRedo) {
        editor.redo();
        count++;
      }
      expect(count, 100);
      expect(editor.state.project, same(tip));
    },
  );
}
