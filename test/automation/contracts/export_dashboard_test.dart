import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';
import 'export_fixture.dart';
import 'video_creation_test.dart' show scene;

const actions = ['get_export_status', 'get_export_result', 'cancel_export'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('no dashboard access with ask or read-only grants', () async {
    for (final mode in [EditAccess.ask, EditAccess.readOnly]) {
      final session = await DesktopSession.open(access: mode);
      for (final action in actions) {
        final response = await session.call(
          action,
          args: {'proposalId': 'unknown'},
        );
        expect(response['isError'], true);
        if (mode == EditAccess.ask) {
          expect(
            response['content'].single['text'],
            contains('FULL_ACCESS_REQUIRED'),
          );
        }
      }
    }
  }, skip: !Platform.isMacOS);

  test(
    'status and cancellation cannot start an export or modify the project',
    () async {
      await useExportFolder();
      final session = await DesktopSession.open(access: EditAccess.full);
      final ctx = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      final reply = await session.call(
        'create_video',
        args: {
          'snapshotId': ctx['snapshotId'],
          'scenes': [scene],
          'narration': script,
        },
      );
      final id = reply['structuredContent']['proposalId'];
      final revision = session.editor.state.revision;
      Future<Map> call(String name) =>
          session.call(name, args: {'proposalId': id});
      for (final name in actions) {
        final response = await call(name);
        expect(
          response['content'].single['text'],
          contains('EXPORT_NOT_FOUND'),
        );
      }
      expect(
        (await call('export_video'))['structuredContent']['status'],
        'running',
      );
      final cancel = await call('cancel_export');
      expect(
        cancel['structuredContent']['status'],
        anyOf('cancelling', 'cancelled'),
      );
      var status = 'cancelling';
      for (var i = 0; i < 40 && status == 'cancelling'; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
        status = (await call(
          'get_export_status',
        ))['structuredContent']['status'];
      }
      expect(status, 'cancelled');
      expect((await call('get_export_result'))['isError'], true);
      expect(
        (await call('cancel_export'))['structuredContent']['status'],
        'cancelled',
      );
      expect(session.editor.state.revision, revision);
      session.editor.undo();
      for (final name in actions) {
        expect((await call(name))['isError'], true);
      }
    },
    skip:
        !Platform.isMacOS || !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
