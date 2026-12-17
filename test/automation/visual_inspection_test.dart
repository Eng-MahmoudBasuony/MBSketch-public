import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  late EditorCubit editor;
  late EditorGrant grant;
  late String snapshot;
  Future<void> open(DoodleProject project) async {
    store = ArtworkStore();
    editor = EditorCubit(store, project: project);
    addTearDown(() async {
      await editor.close();
      store.dispose();
    });
    await editor.rebuild();
    expect(editor.state.error, isNull);
    grant = EditorGrant(editor, visual: true);
    snapshot = grant.read()['snapshotId'];
  }

  Future<void> example() async {
    await open(
      DoodleProject.decode(
        await File('docs/examples/flutter-pub-get/flutter-pub-get.mbsketch')
            .readAsString(),
      ),
    );
  }

  test('metadata access cannot inspect layers or pixels', () async {
    await example();
    final limited = EditorGrant(editor);
    final id = limited.read()['snapshotId'];
    expect(
      () => limited.scene(id, editor.state.scene.id),
      throwsA(ReadFailure.revoked),
    );
    await expectLater(
      limited.frame(id, 0, cancelled: () => false),
      throwsA(ReadFailure.revoked),
    );
  });

  test(
    'paginated layers include hidden text and use the absolute scene clock',
    () async {
      await open(
        DoodleProject(
          scenes: [
            Scene(id: 'intro', holdDuration: 2),
            Scene(
              id: 'main',
              graphics: [
                Graphic(
                  id: 'hidden',
                  visible: false,
                  text: 'مرحبا Flutter',
                  locked: true,
                  groupId: 'team',
                ),
                Graphic(
                  id: 'box',
                  delay: .2,
                  duration: 1,
                  svg: '<svg width="10" height="10"><rect width="10" height="10"/></svg>',
                ),
              ],
              cameras: [CameraMove(start: .4, end: 1.5)],
              audioClips: [
                const SceneAudioClip(
                  id: 'clip',
                  clip: AudioClip(name: 'private.wav', data: 'private bytes'),
                  start: .1,
                  sourceDuration: .6,
                ),
              ],
            ),
          ],
        ),
      );
      final start = editor.state.plan!.segments.last.contentStart;
      final result = grant.scene(snapshot, 'main', limit: 1);
      final hidden = result['graphics'].single;
      expect(hidden['text'], 'مرحبا Flutter');
      expect(hidden['locked'], true);
      expect(hidden['groupId'], 'team');
      expect(hidden.containsKey('startSeconds'), false);
      expect(result['cameras'].single['startSeconds'], start + .4);
      expect(result['audio'].single['startSeconds'], start + .1);
      expect(result.toString(), isNot(contains('private')));
      final cursor = result['nextCursor'];
      expect(
        () => grant.scene(snapshot, 'intro', cursor: cursor),
        throwsA(ReadFailure.staleCursor),
      );
      final second = grant.scene(snapshot, 'main', cursor: cursor, limit: 1);
      expect(second['graphics'].single['startSeconds'], start + .2);
      expect(second.toString(), isNot(contains('<svg')));
      expect(
        () => grant.scene(snapshot, 'main', cursor: cursor),
        throwsA(ReadFailure.staleCursor),
      );
      expect(
        () => grant.scene(snapshot, 'unknown'),
        throwsA(ReadFailure.invalidTarget),
      );
      expect(
        () => grant.scene(snapshot, 'main', limit: 33),
        throwsA(ReadFailure.invalidTarget),
      );
    },
  );

  test(
    'preview matches direct playback with a camera move and no state change',
    () async {
      await open(
        DoodleProject(
          scenes: [
            Scene(
              id: 'scene',
              graphics: [
                Graphic(
                  id: 'shape',
                  x: 200,
                  y: 120,
                  width: 200,
                  height: 180,
                  svg: '<svg width="10" height="10"><rect width="10" height="10" fill="red"/></svg>',
                ),
              ],
              cameras: [
                CameraMove(start: 0, end: 2, toX: 380, toY: 250, toZoom: 1.4),
              ],
            ),
          ],
        ),
      );
      final before = editor.state;
      for (final seconds in [0.0, .5, 1.3, 2.0]) {
        final frame = await grant.frame(
          snapshot,
          seconds,
          maxEdgePx: 320,
          cancelled: () => false,
        );
        expect([frame.width, frame.height], [320, 180]);
        final recorder = ui.PictureRecorder();
        DoodleRenderer(store).paintProject(
          ui.Canvas(recorder),
          const ui.Size(320, 180),
          before.plan!,
          seconds,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(320, 180);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          expect(frame.png, orderedEquals(bytes!.buffer.asUint8List()));
        } finally {
          image.dispose();
          picture.dispose();
        }
      }
      expect(editor.state, same(before));
      expect(editor.canUndo, false);
    },
  );

  test('reject invalid requests, overlap, late cancellation and superseded snapshots', () async {
    await example();
    for (final seconds in [-1.0, double.nan, double.infinity, 10.0]) {
      await expectLater(
        grant.frame(snapshot, seconds, cancelled: () => false),
        throwsA(ReadFailure.invalidTarget),
      );
    }
    await expectLater(
      grant.frame(snapshot, 1, maxEdgePx: 1281, cancelled: () => false),
      throwsA(ReadFailure.invalidTarget),
    );
    var cancelled = false;
    final pending = grant.frame(snapshot, 1, cancelled: () => cancelled);
    final overlap = grant.frame(snapshot, 1, cancelled: () => false);
    cancelled = true;
    await Future.wait([
      expectLater(overlap, throwsA(ReadFailure.busy)),
      expectLater(pending, throwsA(ReadFailure.cancelled)),
    ]);
    final stale = grant.frame(snapshot, 1, cancelled: () => false);
    editor.select(editor.state.scene.graphics.first.id);
    await expectLater(stale, throwsA(ReadFailure.staleCursor));
    final fresh = grant.read()['snapshotId'];
    expect(
      () => grant.scene(snapshot, editor.state.scene.id),
      throwsA(ReadFailure.staleCursor),
    );
    final revoked = grant.frame(fresh, 1, cancelled: () => false);
    grant.revoke();
    await expectLater(revoked, throwsA(ReadFailure.revoked));
  });

  test(
    'repeat reads reuse immutable PNGs only within the same plan and size',
    () async {
      await example();
      final a = await grant.frame(snapshot, 1, cancelled: () => false);
      final next = grant.read()['snapshotId'];
      final b = await grant.frame(next, 1, cancelled: () => false);
      expect(b.png, same(a.png));
      expect(() => b.png[0] = 1, throwsUnsupportedError);
      final smaller = await grant.frame(
        next,
        1,
        maxEdgePx: 200,
        cancelled: () => false,
      );
      expect(smaller.width, 200);
      await editor.rebuild();
      final fresh = grant.read()['snapshotId'];
      final c = await grant.frame(fresh, 1, cancelled: () => false);
      expect(c.png, isNot(same(a.png)));
    },
  );
}
