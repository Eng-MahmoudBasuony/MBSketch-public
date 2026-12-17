import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late EditorCubit editor;
  late Graphic graphic;

  setUp(() async {
    final file = File('docs/examples/flutter-pub-get/flutter-pub-get.mbsketch');
    final project = DoodleProject.decode(await file.readAsString());
    final store = ArtworkStore();
    addTearDown(store.dispose);
    editor = EditorCubit(store, project: project);
    addTearDown(editor.close);
    await editor.rebuild();
    graphic = editor.state.scene.graphics.singleWhere(
      (g) => g.name == 'Manifest illustration',
    );
  });

  EditorGrant connect({bool visual = true}) {
    final grant = EditorGrant(editor, visual: visual, access: EditAccess.full);
    addTearDown(grant.revoke);
    return grant;
  }

  void expectBlocked(EditorGrant grant, String id, Object failure) {
    expect(
      () => grant.changeDuration(id, graphic.id, 2, cancelled: () => false),
      throwsA(failure),
    );
    expect(
      () => grant.changeDrawing(id, graphic.id, 'reverse_stroke', {
        'strokeId': 1,
      }, cancelled: () => false),
      throwsA(failure),
    );
    expect(editor.canUndo, isFalse);
  }

  test('metadata alone never authorizes visual reads or either edit path', () {
    final grant = connect(visual: false);
    final id = grant.read()['snapshotId'];
    expect(
      () => grant.scene(id, editor.state.scene.id),
      throwsA(ReadFailure.revoked),
    );
    expectBlocked(
      grant,
      id,
      isA<EditFailure>().having((e) => e.code, 'code', 'READ_ONLY'),
    );
  });

  test('refresh invalidates both edits and the previous scene cursor', () {
    final grant = connect();
    final scene = editor.state.scene.id;
    final first = grant.read()['snapshotId'];
    final cursor = grant.scene(first, scene, limit: 1)['nextCursor'] as String;
    final fresh = grant.read()['snapshotId'];
    expectBlocked(grant, first, ReadFailure.staleCursor);
    expect(
      () => grant.scene(fresh, scene, cursor: cursor),
      throwsA(ReadFailure.staleCursor),
    );
    expect(grant.scene(fresh, scene)['sceneId'], scene);
  });

  test('grants on the same document isolate snapshots and revocation', () {
    final first = connect();
    final second = connect();
    final id = first.read()['snapshotId'];
    final other = second.read()['snapshotId'];
    expectBlocked(second, id, ReadFailure.staleCursor);
    first.revoke();
    first.revoke();
    expectBlocked(first, id, ReadFailure.revoked);
    expect(first.read, throwsA(ReadFailure.revoked));
    expect(second.scene(other, editor.state.scene.id)['snapshotId'], other);
  });
}
