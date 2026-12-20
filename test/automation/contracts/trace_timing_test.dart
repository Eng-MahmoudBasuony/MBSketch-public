import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';
import 'trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'trace and time in one commit, preserving color fade and delay',
    () async {
      final image = (await traceFixture()).copyWith(delay: .3);
      final original = DoodleProject(
        scenes: [
          Scene(graphics: [image]),
        ],
      );
      final session = await DesktopSession.open(
        access: EditAccess.full,
        project: original,
      );
      final context = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      final result = await session.call(
        'trace_image',
        args: {
          'snapshotId': context['snapshotId'],
          'graphicId': image.id,
          'autoTiming': true,
          'guide': ['M 20 20 L 900 20', 'M 900 60 L 40 60'],
        },
      );
      final response = result['structuredContent'];
      expect(response['status'], 'applied');
      final layers = session.editor.state.project.scenes.single.graphics;
      expect(layers.first.delay, .3);
      expect(layers.first.duration, response['penSeconds']);
      expect(layers.first.duration, greaterThan(image.duration));
      expect(layers.last.duration, closeTo(.4, 1e-8));
      session.editor.undo();
      expect(session.editor.state.project.toJson(), original.toJson());
      expect(session.editor.canUndo, false);
    },
    skip: !Platform.isMacOS,
  );
}
