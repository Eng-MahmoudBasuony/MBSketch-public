import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/pen_pacing.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';
import 'video_creation_test.dart' show scene;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Codex creates guided paths and retained writing as one reversible edit',
    () async {
      final original = DoodleProject(
        settings: const ProjectSettings(entrance: Entrance.fadeIn),
      );
      final session = await DesktopSession.open(
        access: EditAccess.full,
        project: original,
      );
      final editor = session.editor;
      final context = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      Future<Map> create(Object? pen) => session.call(
        'create_video',
        args: {
          'snapshotId': context['snapshotId'],
          'styleId': 'neon',
          'penInk': pen,
          'scenes': [scene],
        },
      );
      for (final bad in [
        null,
        {'style': 'unknown', 'strength': 65},
        {'style': 'brush', 'strength': 101},
        {'style': 'brush', 'strength': -1},
        {'style': 'brush', 'strength': 50.5},
        {'style': 'brush'},
        {'style': 'brush', 'strength': 50, 'more': true},
      ]) {
        expect((await create(bad))['isError'], true, reason: '$bad');
        expect(editor.canUndo, false);
      }
      const pen = {'style': 'brush', 'strength': 65};
      final result = await create(pen);
      expect(result['structuredContent']['penInk'], pen);
      final project = DoodleProject.decode(editor.state.project.encode());
      expect(project.settings.penInk, (style: PenStyle.brush, strength: 65));
      expect(project.settings.retainPressureInk, isTrue);
      expect(project.settings.entrance, Entrance.handDrawn);
      final graphics = project.scenes.single.graphics;
      expect(graphics.first.sourceJson, isNot(contains(penPacingKey)));
      expect(graphics.last.sourceJson[penPacingKey], true);
      expect(
        editor.state.plan!.segments.single.plan.graphics.last.pacing,
        isNotNull,
      );
      editor.undo();
      expect(editor.state.project.toJson(), original.toJson());
      expect(editor.canUndo, isFalse);
    },
    skip: !Platform.isMacOS,
  );
}
