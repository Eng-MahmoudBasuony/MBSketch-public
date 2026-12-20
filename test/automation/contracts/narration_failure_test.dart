import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/editor_grant.dart';
import 'package:mbsketch/features/automation/domain/narration/narrate_storyboard.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';

import 'video_creation_test.dart' show scene;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final revoke in [false, true]) {
    test(
      'narration abort leaves no partial edit and no history, revoke=$revoke',
      () async {
        final original = DoodleProject();
        final store = ArtworkStore();
        final editor = EditorCubit(store, project: original);
        final grant = EditorGrant(
          editor,
          visual: true,
          access: EditAccess.full,
        );
        addTearDown(() async {
          grant.revoke();
          await editor.close();
          await store.dispose();
        });
        await editor.rebuild();
        final snapshot = grant.read()['snapshotId'] as String;
        final script = VideoScript.parse(
          {
            'title': 'demo',
            'voice': 'Samantha',
            'scenes': [
              [
                {'text': 'A line', 'layers': 1},
                {'text': 'Next', 'layers': 1},
              ],
            ],
          },
          [scene],
        );
        var calls = 0;
        final narration = NarrateStoryboard(script, (voice, text) async {
          calls++;
          if (!revoke) throw const EditFailure('LOCAL_VOICE_UNAVAILABLE');
          grant.revoke();
          return Uint8List(0);
        });
        await expectLater(
          grant.createVideo(
            snapshot,
            [scene],
            narration: narration,
            cancelled: () => false,
          ),
          throwsA(
            isA<EditFailure>().having(
              (e) => e.code,
              'code',
              revoke ? 'STALE_CONTEXT' : 'LOCAL_VOICE_UNAVAILABLE',
            ),
          ),
        );
        expect(calls, 1);
        expect(editor.state.project, same(original));
        expect(editor.canUndo, isFalse);
      },
    );
  }
}
