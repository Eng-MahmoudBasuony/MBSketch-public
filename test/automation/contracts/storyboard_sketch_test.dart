import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';
import 'storyboard_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'MCP paints each subject before the next and only then connects them',
    () async {
      final original = DoodleProject();
      final s = await DesktopSession.open(
        access: EditAccess.full,
        project: original,
      );
      final ctx = (await s.call('get_editor_context'))['structuredContent'];
      final first = subject('Laptop', 0);
      Future<Map> create(Map layer) => s.call(
        'create_video',
        args: {
          'snapshotId': ctx['snapshotId'],
          'penInk': {'style': 'brush', 'strength': 65},
          'scenes': [
            {
              'name': 'FTP',
              'zoom': 1,
              'hold': 0,
              'layers': [
                layer,
                subject('Server', 200),
                {
                  'kind': 'path',
                  'value': 'M 0 1 L 100 1',
                  'x': 100,
                  'y': 50,
                  'width': 100,
                  'height': 4,
                  'color': '#005544',
                  'seconds': 1,
                },
              ],
            },
          ],
        },
      );
      for (final bad in [
        {
          ...first,
          'strokes': ['M 0 0 L 101 5'],
        },
        {
          ...first,
          'strokes': ['M 0 0 L 1 1 M 20 20 L 2 2'],
        },
        {
          ...first,
          'fills': [
            {...paint, 'path': '<svg/>'},
          ],
        },
        {...first, 'fills': []},
        {...first, 'kind': 'reference'},
      ]) {
        expect((await create(bad))['isError'], true);
        expect(s.editor.canUndo, false);
      }
      final result = await create(first);
      expect(result['isError'], isNot(true), reason: result.toString());
      final video = DoodleProject.decode(s.editor.state.project.encode());
      final scene = await ScenePlan.build(
        video.scenes.single,
        video.settings,
        s.editor.artworks,
      );
      expect(scene.graphics, hasLength(5));
      for (final i in [0, 2]) {
        final guide = scene.graphics[i], finish = scene.graphics[i + 1];
        expect(guide.graphic.name, i == 0 ? 'Laptop' : 'Server');
        expect(guide.artwork.penStrokes, hasLength(3));
        expect(guide.graphic.sourceJson[traceOwnerKey], finish.graphic.id);
        expect(finish.graphic.svg, contains('#64C9F5'));
        expect(usesColorSweep(finish), true);
        expect(finish.artwork.isRaster, false);
        expect(finish.start, closeTo(guide.playbackEnd, 1e-6));
        expect(finish.playbackEnd, closeTo(i == 0 ? 3 : 6, 1e-6));
        expect(guide.handScale(1), finish.handScale(.55));
      }
      expect(scene.graphics.last.start, closeTo(6, 1e-6));
      s.editor.undo();
      expect(s.editor.state.project.toJson(), original.toJson());
    },
    skip: !Platform.isMacOS,
  );
}
