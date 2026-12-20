import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'desktop_session.dart';

const text = {
  'kind': 'text',
  'value': 'مرحبا HTTP',
  'seconds': 1,
  'x': 20,
  'y': 30,
  'width': 400,
  'height': 40,
  'color': '#142345',
};
final line = {...text, 'kind': 'path', 'value': 'M 2 2 L 30 15', 'y': 90};
final scene = {
  'name': 'Intro',
  'zoom': 1.08,
  'hold': 2,
  'layers': [text, line],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'preserves occupied boards and rejects malformed or excessive scenes',
    () {
      final builder = VideoStoryboard();
      for (final board in [
        Scene(graphics: [Graphic(visible: false)]),
        Scene(cameras: [CameraMove()]),
        Scene(holdDuration: 1),
        Scene(
          voiceover: const AudioClip(name: 'x', data: ''),
        ),
      ]) {
        expect(
          () => builder.build(DoodleProject(scenes: [board]), [scene]),
          throwsA(isA<EditFailure>()),
        );
      }
      for (final rows in [
        [],
        List.filled(13, scene),
        [
          scene,
          {
            ...scene,
            'layers': [
              {...line, 'value': '<script/>'},
            ],
          },
        ],
        [
          {
            ...scene,
            'layers': [
              {...text, 'x': 900},
            ],
          },
        ],
      ]) {
        expect(
          () => builder.build(DoodleProject(), rows),
          throwsA(isA<EditFailure>()),
        );
      }
    },
  );
  test('reports exact layer for out-of-bounds path coordinates', () {
    final invalid = {...line, 'value': 'M 2 2 L 30 45'};
    expect(
      () => VideoStoryboard().build(DoodleProject(), [
        scene,
        {
          ...scene,
          'layers': [text, invalid],
        },
      ]),
      throwsA(
        isA<EditFailure>().having(
          (e) => e.code,
          'location',
          contains('scene 2, layer 2'),
        ),
      ),
    );
  });
  for (final mode in EditAccess.values) {
    test('create_video through bridge ${mode.name}', () async {
      final original = DoodleProject();
      final session = await DesktopSession.open(
        access: mode,
        project: original,
      );
      final editor = session.editor;
      final snapshot = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      Future<Map> create() => session.call(
        'create_video',
        args: {
          'snapshotId': snapshot['snapshotId'],
          'scenes': [scene, scene],
        },
      );
      final result = await create();
      if (mode == EditAccess.readOnly) {
        expect(result['isError'], true);
        expect(editor.canUndo, false);
        return;
      }
      expect(result['isError'], isNot(true), reason: result.toString());
      if (mode == EditAccess.ask) {
        final edits = session.grant.edits;
        expect(edits.preview!.scenes, hasLength(2));
        expect(editor.canUndo, false);
        edits.decide(edits.proposalId, false);
        expect(editor.state.project, same(original));
        expect((await create())['structuredContent']['status'], 'pending');
        edits.decide(edits.proposalId, true);
      }
      final project = editor.state.project;
      expect(project.scenes, hasLength(2));
      expect(project.scenes.first.graphics.first.text, text['value']);
      expect(project.scenes.last.cameras.single.fromZoom, 1.08);
      expect(project.scenes.first.graphics.last.svg, contains('M 2 2'));
      expect((await create())['isError'], true);
      editor.undo();
      expect(editor.state.project.toJson(), original.toJson());
      expect(editor.canUndo, false);
    }, skip: !Platform.isMacOS);
  }
}
