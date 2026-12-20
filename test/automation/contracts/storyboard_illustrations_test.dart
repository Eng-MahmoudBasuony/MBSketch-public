import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/trace_finish.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';

Map<String, Object> illustration(String id, double seconds) => {
  'kind': 'illustration',
  'value': id,
  'x': 0,
  'y': 0,
  'width': 736,
  'height': 414,
  'seconds': seconds,
  'color': '#000000',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'illustrations draw before color, preserve time and undo together',
    () async {
      final original = DoodleProject();
      final session = await DesktopSession.open(
        access: EditAccess.full,
        project: original,
      );
      final ctx = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      Future<Map> create(double seconds) => session.call(
        'create_video',
        args: {
          'snapshotId': ctx['snapshotId'],
          'styleId': 'cartoon',
          'penInk': {'style': 'brush', 'strength': 65},
          'scenes': [
            {
              'name': 'FTP',
              'zoom': 1,
              'hold': 1,
              'layers': [
                illustration('cartoon', seconds),
                illustration('realistic', 5),
              ],
            },
          ],
        },
      );
      expect((await create(.1))['isError'], true);
      expect(session.editor.canUndo, false);
      final reply = await create(6);
      expect(reply['isError'], isNot(true), reason: reply.toString());
      final saved = DoodleProject.decode(session.editor.state.project.encode());
      final layers = saved.scenes.single.graphics;
      final finishes = layers.where((g) => rasterArtwork(g) != null);
      expect(finishes, hasLength(2));
      for (final (i, finish) in finishes.indexed) {
        expect(finish.sourceJson[traceFinishKey], true);
        expect(finish.sourceJson[colorSweepKey], true);
        final ink = layers.where(
          (g) => g.sourceJson[traceOwnerKey] == finish.id,
        );
        expect(ink, isNotEmpty);
        expect(finish.duration, greaterThan((i == 0 ? 6 : 5) * .25));
        for (final g in ink) {
          expect(g.svg, contains('<path'));
          expect(layers.indexOf(g), lessThan(layers.indexOf(finish)));
        }
        final duration = ink.fold<double>(
          finish.duration,
          (t, g) => t + g.delay + g.duration,
        );
        expect(duration + finish.delay, closeTo(i == 0 ? 6 : 5, .0001));
      }
      session.editor.undo();
      expect(session.editor.state.project.toJson(), original.toJson());
    },
    skip: !Platform.isMacOS,
  );
}
