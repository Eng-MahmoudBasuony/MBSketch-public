import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/pen_pacing.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';

import 'desktop_session.dart';

Graphic drawing(
  String path, {
  bool active = false,
  bool reverse = false,
}) => Graphic(
  sourceJson: {if (active) penPacingKey: true},
  width: 960,
  height: 540,
  svg:
      '<svg xmlns="http://www.w3.org/2000/svg" width="960" height="540" '
      'viewBox="0 0 960 540" data-mbsketch-reveal="centerline" '
      '${reverse ? 'data-mbsketch-strokes-v1="-1,2"' : ''} data-mbsketch-viewport="source">'
      '<path d="$path" stroke="#123456" stroke-width="4" fill="none" stroke-linecap="round"/></svg>',
);

const split = 'M 100 80 L 200 80 M 400 80 L 500 80';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'duration responds to placed length, contact count and lift distance',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      Future<PenPacing> measure(Graphic g) async =>
          PenPacing.build(g, await store.load(g))!;
      final line = drawing('M 100 80 L 300 80');
      final single = await measure(line);
      final joined = await measure(
        drawing('M 100 80 L 200 80 M 200 80 L 300 80'),
      );
      final spaced = await measure(drawing(split));
      expect(joined.distance, single.distance);
      expect(joined.seconds, greaterThan(single.seconds));
      expect(spaced.seconds, greaterThan(joined.seconds));
      expect(spaced.travelSeconds, greaterThan(0));
      expect(
        (await measure(line.copyWith(width: 480, height: 270))).seconds,
        lessThan(single.seconds),
      );
      expect(
        spaced.duration(30) * 30,
        closeTo((spaced.seconds * 30).ceil(), 1e-8),
      );
    },
  );

  test(
    'reversed reveal follows nib and leaves the gap unpainted during lift',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      const settings = ProjectSettings();
      final plan = await ScenePlan.build(
        Scene(graphics: [drawing(split, active: true, reverse: true)]),
        settings,
        store,
      );
      final renderer = DoodleRenderer(store);
      final pacing = plan.graphics.single.pacing!;
      final contact = (1 - pacing.travelSeconds / pacing.seconds) / 2;
      for (final t in [contact / 2, .5, 1 - contact / 2]) {
        final recorder = PictureRecorder();
        final tip = renderer
            .paintInk(
              Canvas(recorder),
              settings,
              plan.graphics,
              t,
              showHand: false,
            )!
            .point;
        final picture = recorder.endRecording();
        final image = await picture.toImage(540, 110);
        final pixels = (await image.toByteData())!;
        int alpha(int x, int y) => pixels.getUint8((y * 540 + x) * 4 + 3);
        if (t == .5) {
          expect(tip.dy, lessThan(80));
          expect(tip.dx, closeTo(250, .01));
          expect(alpha(250, 80), 0);
          expect(alpha(410, 80), 0);
        } else {
          expect(alpha(tip.dx.round(), tip.dy.round()), greaterThan(0));
          expect(alpha(tip.dx.round() + (t < .5 ? -10 : 10), 80), 0);
        }
        image.dispose();
        picture.dispose();
      }
    },
  );

  test('proposal, persistence, repeated application and one undo', () async {
    final graphic = drawing(split);
    final original = DoodleProject(
      scenes: [
        Scene(graphics: [graphic]),
      ],
    );
    final session = await DesktopSession.open(
      access: EditAccess.ask,
      project: original,
    );
    final editor = session.editor;
    Future<Map> apply() async {
      final context = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      return (await session.call(
        'auto_time_drawing',
        args: {'snapshotId': context['snapshotId'], 'graphicId': graphic.id},
      ))['structuredContent'];
    }

    expect(
      editor.state.plan!.segments.first.plan.graphics.first.pacing,
      isNull,
    );
    final proposal = await apply();
    expect(proposal['status'], 'pending');
    expect(editor.canUndo, false);
    session.grant.edits.decide(proposal['proposalId'], true);
    await editor.rebuild();
    final saved = DoodleProject.decode(editor.state.project.encode());
    final plan = await ProjectPlan.build(saved, editor.artworks);
    final layer = plan.segments.first.plan.graphics.first;
    expect(layer.pacing, isNotNull);
    expect(layer.duration, proposal['penSeconds']);
    expect((await apply())['status'], 'unchanged');
    editor.undo();
    expect(editor.state.project.toJson(), original.toJson());
    expect(editor.canUndo, false);
  }, skip: !Platform.isMacOS);
}
