import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/graphic_transform.dart';

const _limit = 100; // Existing product policy, independently asserted by tests.

int undoAll(EditorCubit editor) {
  var count = 0;
  while (editor.canUndo) {
    editor.undo();
    count++;
    if (count > 1000) fail('Undo did not terminate');
  }
  return count;
}

int redoAll(EditorCubit editor) {
  var count = 0;
  while (editor.canRedo) {
    editor.redo();
    count++;
    if (count > 1000) fail('Redo did not terminate');
  }
  return count;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore artworks;
  late EditorCubit editor;
  late DoodleProject original;

  setUp(() {
    artworks = ArtworkStore();
    original = DoodleProject(
      id: 'history-project',
      scenes: [
        Scene(
          id: 'history-scene',
          graphics: [
            Graphic(
              id: 'moving',
              x: 10,
              y: 20,
              duration: 3,
              delay: 2,
              svg: '<svg width="20" height="20"><path d="M0 0L20 20" stroke="black"/></svg>',
            ),
            Graphic(id: 'locked', x: 70, locked: true),
          ],
        ),
        Scene(id: 'other-scene'),
      ],
    );
    editor = EditorCubit(artworks, project: original);
    editor.saved();
    editor.select('moving');
  });
  tearDown(() async {
    await editor.close();
    await artworks.dispose();
  });

  void gesture() {
    editor.beginGesture();
    editor.moveSelection(const ui.Offset(1, 0), history: false);
    editor.moveSelection(const ui.Offset(1, 0), history: false);
    editor.endGesture();
  }

  test(
    'ordinary edits keep the latest 100 snapshots and redo the exact tip',
    () {
      for (var i = 1; i <= 125; i++) {
        editor.change(editor.state.project.copyWith(title: 'edit-$i'));
      }
      final tip = editor.state.project;
      expect(undoAll(editor), _limit);
      expect(editor.state.project.title, 'edit-25');
      expect(redoAll(editor), _limit);
      expect(identical(editor.state.project, tip), true);
      expect(undoAll(editor), _limit);
    },
  );

  test(
    'more than 100 gestures retain only the latest 100 single-step changes',
    () {
      for (var i = 0; i < 125; i++) {
        gesture();
      }
      final tip = editor.state.project;
      expect(editor.state.scene.graphics.first.x, 260);
      expect(undoAll(editor), _limit);
      expect(editor.state.scene.graphics.first.x, 60);
      expect(redoAll(editor), _limit);
      expect(identical(editor.state.project, tip), true);
      expect(undoAll(editor), _limit);
    },
  );

  test('ordinary and gesture edits share one chronological capacity', () {
    for (var i = 1; i <= 120; i++) {
      if (i.isEven) {
        gesture();
      } else {
        editor.change(editor.state.project.copyWith(title: 'edit-$i'));
      }
    }
    final tip = editor.state.project;
    expect(undoAll(editor), _limit);
    expect(editor.state.project.title, 'edit-19');
    expect(editor.state.scene.graphics.first.x, 30);
    expect(redoAll(editor), _limit);
    expect(identical(editor.state.project, tip), true);
  });

  for (final useGesture in [false, true]) {
    test(
      'a new ${useGesture ? 'gesture' : 'ordinary edit'} discards only the redo branch',
      () {
        for (var i = 0; i < 110; i++) {
          gesture();
        }
        for (var i = 0; i < 35; i++) {
          editor.undo();
        }
        final before = editor.state.project;
        expect(editor.canRedo, true);
        if (useGesture) {
          gesture();
        } else {
          editor.change(before.copyWith(title: 'replacement'));
        }
        expect(editor.canRedo, false);
        editor.undo();
        expect(identical(editor.state.project, before), true);
        expect(undoAll(editor), 65);
      },
    );
  }

  test(
    'begin/end without a changed snapshot preserves dirty, undo and redo',
    () {
      editor.change(original.copyWith(title: 'edit'));
      editor.undo();
      expect(editor.dirty, false);
      editor.beginGesture();
      editor.selectAll();
      editor.endGesture();
      editor.endGesture();
      expect(identical(editor.state.project, original), true);
      expect(editor.dirty, false);
      expect(editor.canUndo, false);
      expect(editor.canRedo, true);
      editor.redo();
      expect(editor.state.project.title, 'edit');
    },
  );

  test(
    'history-free intermediate updates become one step only on gesture end',
    () {
      editor.beginGesture();
      for (var i = 0; i < 12; i++) {
        editor.moveSelection(const ui.Offset(1, 0), history: false);
        expect(editor.canUndo, false);
      }
      final tip = editor.state.project;
      editor.endGesture();
      editor.endGesture();
      expect(editor.state.scene.graphics.first.x, 22);
      expect(editor.state.selection, {'moving'});
      editor.undo();
      expect(identical(editor.state.project, original), true);
      expect(editor.canUndo, false);
      editor.redo();
      expect(identical(editor.state.project, tip), true);
      expect(editor.state.scene.graphics[1].x, 70);
      expect(editor.state.project.id, original.id);
      expect(editor.state.scene.id, original.scenes.first.id);
      expect(editor.state.scene.graphics.first.duration, 3);
      expect(editor.state.scene.graphics.first.delay, 2);
    },
  );

  test(
    'zero-delta update retains the existing snapshot-identity history policy',
    () {
      editor.beginGesture();
      editor.moveSelection(ui.Offset.zero, history: false);
      editor.endGesture();
      expect(
        editor.state.scene.graphics.first.rect,
        original.scenes.first.graphics.first.rect,
      );
      expect(undoAll(editor), 1);
      expect(identical(editor.state.project, original), true);
    },
  );

  test(
    'resize and rotate gestures obey the same limit and preserve metadata',
    () {
      for (var i = 0; i < 110; i++) {
        editor.beginGesture();
        if (i.isEven) {
          editor.resizeSelectionFromHandle(
            ResizeHandle.right,
            const ui.Offset(1, 0),
          );
        } else {
          editor.rotateSelection(.01);
        }
        editor.endGesture();
      }
      final tip = editor.state.project;
      expect(undoAll(editor), _limit);
      expect(redoAll(editor), _limit);
      expect(editor.state.project.encode(), tip.encode());
      expect(
        editor.state.scene.graphics[1],
        same(original.scenes.first.graphics[1]),
      );
    },
  );

  test(
    'load clears existing undo and redo and marks the replacement saved',
    () {
      gesture();
      gesture();
      editor.undo();
      final replacement = DoodleProject(title: 'replacement');
      editor.load(replacement);
      expect(editor.canUndo, false);
      expect(editor.canRedo, false);
      expect(editor.dirty, false);
      editor.undo();
      editor.redo();
      expect(identical(editor.state.project, replacement), true);
    },
  );

  test(
    'undo/redo still follows the selected scene identity and clears selection',
    () {
      editor.selectScene(1);
      final sceneId = editor.state.scene.id;
      editor.change(editor.state.project.copyWith(title: 'second scene'));
      editor.undo();
      expect(editor.state.scene.id, sceneId);
      expect(editor.state.selection, isEmpty);
      editor.redo();
      expect(editor.state.scene.id, sceneId);
    },
  );
}
