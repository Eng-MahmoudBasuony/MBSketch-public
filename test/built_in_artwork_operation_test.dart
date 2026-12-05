import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/features/library/application/use_cases/built_in_artwork_operation.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'pending built-in artwork is discarded when its editor closes',
    () async {
      final art = ArtworkStore();
      addTearDown(art.dispose);
      final editor = EditorCubit(art);
      final original = editor.state.project;
      final read = Completer<Graphic>();
      final operation = BuiltInArtworkOperation(
        editor,
        read: (_) => read.future,
      );
      final inserting = operation.run({'asset': 'borrowed-source'});
      await editor.close();
      read.complete(Graphic(svg: '<svg/>'));
      await inserting;
      expect(editor.state.project, same(original));
    },
  );
  test('a closed editor never starts a new artwork read', () async {
    final art = ArtworkStore();
    addTearDown(art.dispose);
    final editor = EditorCubit(art);
    await editor.close();
    var reads = 0;
    await BuiltInArtworkOperation(
      editor,
      read: (_) async {
        reads++;
        return Graphic(svg: '<svg/>');
      },
    ).run({});
    expect(reads, 0);
  });
}
