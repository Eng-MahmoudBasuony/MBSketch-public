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
  late DoodleProject project;
  late Graphic layer;
  late EditorGrant grant;
  late String snapshot;
  int reviews = 0;
  Future<void> open(EditAccess access) async {
    final store = ArtworkStore();
    project = DoodleProject.decode(
      await File('docs/examples/flutter-pub-get/flutter-pub-get.mbsketch')
          .readAsString(),
    );
    editor = EditorCubit(store, project: project);
    grant = EditorGrant(
      editor,
      visual: true,
      access: access,
      onReview: (_) => reviews++,
    );
    addTearDown(() async {
      grant.revoke();
      await editor.close();
      store.dispose();
    });
    await editor.rebuild();
    layer = editor.state.scene.graphics.firstWhere(
      (g) => !g.locked && g.visible && g.groupId == null && g.duration > 0,
    );
    editor.select(layer.id);
    snapshot = grant.read()['snapshotId'];
    reviews = 0;
  }

  Future<Map<String, dynamic>> change({
    double? seconds,
    bool cancel = false,
  }) async => grant.changeDuration(
    snapshot,
    layer.id,
    seconds ?? layer.duration * 2,
    cancelled: () => cancel,
  );

  test('read only blocks writes even with scene access', () async {
    await open(EditAccess.readOnly);
    await expectLater(change(), throwsA(isA<EditFailure>()));
    expect(editor.canUndo, false);
  });
  test('full applies exactly once, no-op skips history and undo restores the project', () async {
    await open(EditAccess.full);
    expect((await change(seconds: layer.duration))['status'], 'unchanged');
    expect(editor.canUndo, false);
    expect((await change())['status'], 'applied');
    expect(reviews, 0);
    expect(
      editor.state.scene.graphics.firstWhere((g) => g.id == layer.id).duration,
      layer.duration * 2,
    );
    await expectLater(change(), throwsA(ReadFailure.staleCursor));
    editor.undo();
    expect(editor.state.project.toJson(), project.toJson());
    expect(editor.canUndo, false);
    editor.redo();
    expect(
      editor.state.scene.graphics.firstWhere((g) => g.id == layer.id).duration,
      layer.duration * 2,
    );
  });
  test('review renders two frames and waits for local approval', () async {
    await open(EditAccess.ask);
    final reply = await change();
    expect(reply['status'], 'pending');
    expect(grant.edits.preview!.before.png, isNotEmpty);
    expect(grant.edits.preview!.after.png, isNotEmpty);
    expect(editor.canUndo, false);
    await expectLater(change(), throwsA(isA<EditFailure>()));
    final id = reply['proposalId'];
    grant.edits.decide(id, true);
    grant.edits.decide(id, true);
    expect(grant.edits.status(id)['status'], 'applied');
    expect(editor.state.revision, 1);
    editor.undo();
    expect(editor.state.project.toJson(), project.toJson());
  });
  test(
    'invalid inputs, cancellation, rejection and stale selection cannot commit',
    () async {
      await open(EditAccess.ask);
      await expectLater(
        change(seconds: double.nan),
        throwsA(isA<EditFailure>()),
      );
      await expectLater(change(cancel: true), throwsA(isA<EditFailure>()));
      final first = (await change())['proposalId'];
      grant.edits.decide(first, false);
      expect(grant.edits.status(first)['status'], 'rejected');
      final second = (await change())['proposalId'];
      grant.edits.decide(first, true);
      expect(grant.edits.status(second)['status'], 'pending');
      editor.select(null);
      grant.edits.decide(second, true);
      expect(grant.edits.status(second)['status'], 'stale');
      expect(editor.canUndo, false);
    },
  );
  test('disconnect revokes a pending edit', () async {
    await open(EditAccess.ask);
    final reply = await change();
    grant.revoke();
    grant.edits.decide(reply['proposalId'], true);
    expect(editor.canUndo, false);
  });
}
