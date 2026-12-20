import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';
import 'trace_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('trace_image through desktop bridge', () {
    late Graphic original;
    late DesktopSession session;
    Future<Map> call(String name, Map fields) async {
      final context = await session.call('get_editor_context');
      return session.call(
        name,
        args: {
          'snapshotId': context['structuredContent']['snapshotId'],
          'graphicId': original.id,
          ...fields,
        },
      );
    }

    Future<void> approve() async {
      final edits = session.grant.edits;
      edits.decide(edits.proposalId, true);
      await session.editor.rebuild();
    }

    setUp(() async {
      original = await traceFixture();
      session = await DesktopSession.open(
        access: EditAccess.ask,
        project: DoodleProject(
          scenes: [
            Scene(graphics: [original]),
          ],
        ),
      );
    });
    test(
      'auto outlines, color pass, rejection, round trip and single undo',
      () async {
        final editor = session.editor;
        final before = editor.state.project;
        expect(
          (await call('trace_image', {}))['structuredContent']['status'],
          'pending',
        );
        final edits = session.grant.edits;
        edits.decide(edits.proposalId, false);
        expect(editor.canUndo, false);
        await call('trace_image', {});
        await approve();
        final saved = DoodleProject.decode(editor.state.project.encode());
        final layers = saved.scenes.single.graphics;
        expect(layers.length, 2);
        expect(layers.first.id, original.id);
        expect(layers.first.svg, contains(' Q '));
        expect(rasterArtwork(layers.first), isNull);
        expect(
          rasterBytes(rasterArtwork(layers.last)!),
          rasterBytes(rasterArtwork(original)!),
        );
        expect(editor.state.plan!.duration, closeTo(2, 1e-8));
        final info = (await call('get_drawing_style', {}))['structuredContent'];
        expect(info['routeSupported'], true);
        expect(info['styleSupported'], true);
        editor.undo();
        expect(editor.state.project.toJson(), before.toJson());
        expect(editor.canUndo, false);
      },
    );
    test(
      'guided paths align tip and painted endpoint before and after reversal',
      () async {
        for (final path in ['M 0 0 L 999 5', 'M 0 0 L 5 5 "', 'M 0 0 L 0 0']) {
          final bad = await call('trace_image', {
            'guide': [path],
          });
          expect(bad['isError'], true);
        }
        expect(session.editor.canUndo, false);
        final response = await call('trace_image', {
          'keepColor': false,
          'guide': ['M 100 80 L 500 80'],
        });
        expect(response['structuredContent']['status'], 'pending');
        await approve();
        final editor = session.editor;
        final renderer = DoodleRenderer(editor.artworks);
        for (final reverse in [false, true]) {
          if (reverse) {
            await call('reverse_stroke', {'strokeId': 1});
            await approve();
          }
          final layer = editor.state.plan!.segments.single.plan.graphics.single;
          for (final f in [.2, .5, .8]) {
            final recorder = PictureRecorder();
            final pose = renderer.paintInk(
              Canvas(recorder),
              editor.state.project.settings,
              [layer],
              2 * f,
              showHand: false,
            );
            final x = (reverse ? 500 - 400 * f : 100 + 400 * f).round();
            expect(
              (pose!.point - Offset(x.toDouble(), 80)).distance,
              lessThan(.1),
            );
            final picture = recorder.endRecording();
            final image = await picture.toImage(960, 100);
            final pixels = (await image.toByteData())!;
            int alpha(int x) => pixels.getUint8((80 * 960 + x) * 4 + 3);
            expect(alpha(x), greaterThan(0));
            expect(alpha(x + (reverse ? -10 : 10)), 0);
            image.dispose();
            picture.dispose();
          }
        }
      },
    );
  }, skip: !Platform.isMacOS);
}
