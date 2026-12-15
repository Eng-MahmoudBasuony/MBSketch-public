import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/segment_preview/domain/use_cases/preview_start_operation.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/timeline_view/domain/sessions/playback_scope_cubit.dart';
import 'package:mbsketch/core/media/audio_playback.dart';

class PauseBoundary extends AudioPlayback {
  Completer<void>? gate;
  int calls = 0;
  bool disposed = false;
  @override
  Future<void> pause() async {
    calls++;
    await gate?.future;
  }

  @override
  Future<void> dispose() async => disposed = true;
}

Future<bool> prepared(PreviewStartRequest request) async {
  await request.pauseAudio();
  return request.isCurrent;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore art;
  late EditorCubit editor;
  late PlaybackScopeCubit scope;
  late PauseBoundary audio;
  late PreviewStartOperation operation;
  DoodleProject fixture(String id) => DoodleProject(
    id: id,
    scenes: [
      Scene(
        id: 'scene-$id',
        holdDuration: 3,
        graphics: [
          Graphic(
            id: 'target',
            duration: 1,
            svg: '<svg width="10" height="10"><rect width="10" height="10"/></svg>',
          ),
        ],
      ),
    ],
  );
  setUp(() async {
    art = ArtworkStore();
    editor = EditorCubit(art, project: fixture('first'));
    scope = PlaybackScopeCubit();
    audio = PauseBoundary();
    operation = PreviewStartOperation(editor, scope, audio);
    await editor.rebuild();
    scope.reconcile(
      editor.state.plan,
      editor.state.scene.id,
      editor.state.selection,
    );
  });
  tearDown(() async {
    operation.close();
    await scope.close();
    await editor.close();
    await art.dispose();
  });
  test('valid startup borrows the current plan and scope', () async {
    final request = operation.begin()!;
    expect(request.plan, same(editor.state.plan));
    expect(request.scope, same(scope.state));
    expect(await prepared(request), true);
    expect(audio.calls, 1);
  });
  test(
    'project scope permits unrelated selection and equal scope values',
    () async {
      final request = operation.begin()!;
      audio.gate = Completer<void>();
      final result = prepared(request);
      editor.select('target');
      scope.reconcile(
        editor.state.plan,
        editor.state.scene.id,
        editor.state.selection,
      );
      scope.setLoop(true);
      scope.setLoop(false);
      audio.gate!.complete();
      expect(await result, true);
    },
  );
  for (final reason in ['stop', 'scope', 'project', 'close']) {
    test(
      '$reason rejects a late pause result without owning dependencies',
      () async {
        final request = operation.begin()!;
        audio.gate = Completer<void>();
        final result = prepared(request);
        switch (reason) {
          case 'stop':
            operation.invalidate();
          case 'scope':
            scope.choose(PlaybackScope.scene, editor.state.scene.id, {});
          case 'project':
            editor.load(fixture('new'));
            await editor.rebuild();
          case 'close':
            operation.close();
        }
        audio.gate!.complete();
        expect(await result, false);
        expect(editor.isClosed, false);
        expect(scope.isClosed, false);
        expect(audio.disposed, false);
      },
    );
  }
  test('newest startup wins without adding a seek queue', () async {
    audio.gate = Completer<void>();
    final older = prepared(operation.begin()!);
    final latest = prepared(operation.begin()!);
    audio.gate!.complete();
    expect(await older, false);
    expect(await latest, true);
  });
  test(
    'busy and unplayable contexts do not pause audio or invalidate a request',
    () async {
      scope.choose(PlaybackScope.selection, editor.state.scene.id, {});
      expect(operation.begin(), isNull);
      expect(audio.calls, 0);
      scope.choose(PlaybackScope.project, editor.state.scene.id, {});
      editor.change(editor.state.project.copyWith(title: 'edit'));
      expect(editor.state.busy, true);
      expect(operation.begin(), isNull);
      expect(audio.calls, 0);
      await editor.rebuild();
    },
  );
  test(
    'pause failures propagate and do not poison subsequent startup',
    () async {
      audio.gate = Completer<void>();
      final result = prepared(operation.begin()!);
      final assertion = expectLater(result, throwsStateError);
      audio.gate!.completeError(StateError('pause failed'));
      await assertion;
      audio.gate = null;
      expect(await prepared(operation.begin()!), true);
    },
  );
  test('closing prevents new startup and borrowing disposed Cubits', () async {
    operation.close();
    expect(operation.begin(), isNull);
    expect(audio.calls, 0);
  });
}
