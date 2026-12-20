import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';

import 'desktop_session.dart';
import 'export_fixture.dart';
import 'video_creation_test.dart' show scene;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('lines must cover each scene exactly and accept only plain speech', () {
    final lines = VideoScript.parse(script, [scene]).scenes.single;
    expect(lines.single.layers, 2);
    for (final invalid in [
      {...script, 'voice': 'unknown'},
      {...script, 'scenes': []},
      {...script, 'path': 'untrusted'},
      for (final line in [
        {'text': '[[rate 900]]', 'layers': 2},
        {'text': 'talk', 'layers': 1},
        {'text': 'talk', 'layers': 3},
        {'text': '', 'layers': 2},
        {'text': 'a' * 281, 'layers': 2},
      ])
        {
          ...script,
          'scenes': [
            [line],
          ],
        },
    ]) {
      expect(
        () => VideoScript.parse(invalid, [scene]),
        throwsA(isA<EditFailure>()),
      );
    }
  });

  test(
    'export requires full access and a matching applied narration',
    () async {
      for (final mode in EditAccess.values) {
        final session = await DesktopSession.open(access: mode);
        final result = await session.call(
          'export_video',
          args: {'proposalId': 'unknown'},
        );
        expect(result['isError'], true);
        expect(session.editor.canUndo, isFalse);
      }
    },
    skip: !Platform.isMacOS,
  );

  test(
    'one native narrated edit exports once, reopens and undoes',
    () async {
      await useExportFolder();
      final initial = DoodleProject();
      final session = await DesktopSession.open(
        access: EditAccess.full,
        project: initial,
      );
      final ctx = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      final reply = await session.call(
        'create_video',
        args: {
          'snapshotId': ctx['snapshotId'],
          'scenes': [scene],
          'narration': script,
          'penInk': {'style': 'brush', 'strength': 65},
        },
      );
      expect(reply['isError'], isNot(true), reason: reply.toString());
      final review = reply['structuredContent']['qualityReview'];
      expect(review['scenes'], 1);
      expect(review['counts'], contains('timing'));
      final id = reply['structuredContent']['proposalId'];
      Future<Map> poll() =>
          session.call('export_video', args: {'proposalId': id});
      var result = (await poll())['structuredContent'];
      for (var n = 0; n < 80 && result['status'] == 'running'; n++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        result = (await poll())['structuredContent'];
      }
      expect(result['status'], 'completed', reason: result.toString());
      expect((await poll())['structuredContent'], result);
      for (final action in [
        'cancel_export',
        'get_export_status',
        'get_export_result',
      ]) {
        final response = (await session.call(
          action,
          args: {'proposalId': id},
        ))['structuredContent'];
        expect(response['status'], 'completed');
        expect(response.containsKey('video'), action == 'get_export_result');
      }
      expect(await File(result['video']).length(), greaterThan(1000));
      expect(
        await File(result['script']).readAsString(),
        'بروتوكول نقل الملفات',
      );
      final project = DoodleProject.decode(
        await File(result['project']).readAsString(),
      );
      expect(project.title, 'FTP');
      final data = project.scenes.single.audioClips.single.clip.data;
      expect(base64Decode(data).length, greaterThan(2000));
      expect(
        session.editor.state.plan!.segments.single.plan.graphics.every(
          (g) => g.voiceClock != null,
        ),
        true,
      );
      session.editor.undo();
      expect(session.editor.state.project.toJson(), initial.toJson());
      expect((await poll())['isError'], true);
    },
    skip:
        !Platform.isMacOS || !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
