import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/features/image_elements/application/use_cases/image_import_operation.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/image_elements/application/image_import.dart';

class _ControlledImport extends ImageImport {
  _ControlledImport(super.artworks);
  final pending = <Completer<Graphic>>[];
  final calls = <({String name, Uint8List bytes, Size board})>[];
  @override
  Future<Graphic> create(String name, Uint8List bytes, Size board) {
    calls.add((name: name, bytes: bytes, board: board));
    final gate = Completer<Graphic>();
    pending.add(gate);
    return gate.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late _ControlledImport importer;
  late ImageImportOperation operation;
  late DoodleProject original;
  setUp(() {
    art = ArtworkStore();
    original = DoodleProject(
      id: 'project',
      scenes: [
        Scene(id: 'first'),
        Scene(id: 'second'),
      ],
    );
    editor = EditorCubit(art, project: original);
    importer = _ControlledImport(art);
    operation = ImageImportOperation(importer, editor);
  });
  tearDown(() async {
    await editor.close();
    await art.dispose();
  });
  Graphic result(String name) => Graphic(
    name: name,
    svg: '<svg width="20" height="10"><rect width="20" height="10" fill="blue"/></svg>',
    width: 20,
    height: 10,
  );

  for (final action in [
    'project',
    'scene',
    'closed',
    'roundtrip',
    'same-id-load',
    'unrelated',
    'board',
  ]) {
    test('post-create completion preserves $action policy', () async {
      var open = true;
      var beforeAdds = 0;
      final bytes = Uint8List.fromList([1, 2, 3]);
      final pending = operation.run(
        'pending.png',
        bytes,
        projectId: original.id,
        sceneId: original.scenes.first.id,
        isOpen: () => open,
        beforeAdd: () {
          expect(editor.state.scene.graphics, isEmpty);
          beforeAdds++;
        },
      );
      expect(importer.calls.single.bytes, same(bytes));
      expect(importer.calls.single.board, original.settings.size);
      switch (action) {
        case 'project':
          editor.load(DoodleProject(id: 'other'));
        case 'scene':
          editor.selectScene(1);
        case 'closed':
          open = false;
        case 'roundtrip':
          editor.selectScene(1);
          editor.selectScene(0);
        case 'same-id-load':
          editor.load(original.copyWith(title: 'Reloaded'));
        case 'unrelated':
          editor.change(original.copyWith(title: 'Other edit'));
        case 'board':
          editor.change(
            original.copyWith(settings: const ProjectSettings(aspect: 1)),
          );
      }
      final graphic = result('pending.png');
      importer.pending.single.complete(graphic);
      await pending;
      final accepted = [
        'roundtrip',
        'same-id-load',
        'unrelated',
        'board',
      ].contains(action);
      expect(beforeAdds, accepted ? 1 : 0);
      expect(editor.state.scene.graphics.length, accepted ? 1 : 0);
      if (accepted) {
        expect(editor.state.scene.graphics.single, same(graphic));
        expect(editor.state.selection, {graphic.id});
        if (action == 'unrelated') {
          expect(editor.state.project.title, 'Other edit');
        }
        if (action == 'same-id-load') {
          expect(editor.state.project.title, 'Reloaded');
        }
        // The size was captured at create invocation, not after the wait.
        expect(importer.calls.single.board, original.settings.size);
      }
    });
  }

  test(
    'already stale target still prepares with current board before rejection',
    () async {
      final other = DoodleProject(
        id: 'other',
        settings: const ProjectSettings(aspect: 1),
      );
      editor.load(other);
      var added = false;
      final pending = operation.run(
        'selected.png',
        Uint8List(0),
        projectId: original.id,
        sceneId: original.scenes.first.id,
        isOpen: () => true,
        beforeAdd: () => added = true,
      );
      expect(importer.calls.single.board, other.settings.size);
      importer.pending.single.complete(result('selected.png'));
      await pending;
      expect(added, isFalse);
      expect(editor.state.scene.graphics, isEmpty);
    },
  );

  test(
    'preparation failure propagates without preview stop, mutation or history',
    () async {
      var beforeAdds = 0;
      final pending = operation.run(
        'bad.png',
        Uint8List(0),
        projectId: original.id,
        sceneId: original.scenes.first.id,
        isOpen: () => true,
        beforeAdd: () => beforeAdds++,
      );
      final assertion = expectLater(pending, throwsA(isA<FormatException>()));
      importer.pending.single.completeError(
        const FormatException('bad fixture'),
      );
      await assertion;
      expect(beforeAdds, 0);
      expect(editor.state.project, same(original));
      expect(editor.canUndo, isFalse);
    },
  );

  test(
    'independent waits retain completion order and stop-before-add history',
    () async {
      final applied = <String>[];
      Future<void> run(String name) => operation.run(
        name,
        Uint8List(0),
        projectId: original.id,
        sceneId: original.scenes.first.id,
        isOpen: () => true,
        beforeAdd: () {
          expect(editor.state.scene.graphics.map((g) => g.name), applied);
          applied.add(name);
        },
      );
      final first = run('first');
      final second = run('second');
      final g1 = result('first'), g2 = result('second');
      importer.pending[1].complete(g2);
      await second;
      importer.pending[0].complete(g1);
      await first;
      expect(applied, ['second', 'first']);
      expect(editor.state.scene.graphics, [g2, g1]);
      editor.undo();
      expect(editor.state.scene.graphics, [g2]);
      editor.undo();
      expect(editor.state.project, same(original));
      editor.redo();
      editor.redo();
      expect(editor.state.scene.graphics, [g2, g1]);
    },
  );
}
