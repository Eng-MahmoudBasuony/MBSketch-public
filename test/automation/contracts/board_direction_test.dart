import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/board_action.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/board_motion.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/domain/direction/board_director.dart';
import 'package:mbsketch/features/automation/domain/direction/transfer_intent.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/narration/video_script.dart';
import 'package:mbsketch/features/automation/domain/video_storyboard.dart';

import 'desktop_session.dart';
import 'storyboard_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'distinguishes transfer from requests, negation and conflicting directions',
    () {
      expect(
        transferIntent(
          'تَنْتَقِلُ البَيَانَاتُ مِنَ الخَادِمِ إِلَى حَاسُوبِكَ.',
        ),
        TransferIntent.download,
      );
      expect(
        transferIntent('Upload a file to the server'),
        TransferIntent.upload,
      );
      for (final text in [
        'لا تنتقل الصورة من العميل إلى الخادم',
        'Download?',
        'Upload and download',
        'يطلب العميل الملف',
        'send a command from client to server',
      ]) {
        expect(transferIntent(text), isNull, reason: text);
      }
    },
  );
  test('stable across seeks and mirrored layouts', () {
    const a = Rect.fromLTWH(0, 0, 100, 80), b = Rect.fromLTWH(220, 0, 80, 70);
    final point = transferPosition(a, b, .25);
    expect(point.dx, lessThan(transferPosition(a, b, .75).dx));
    expect(point, transferPosition(b, a, .75));
    expect(transferPosition(a, b, .25), point);
  });
  test('a transfer follows the assigned line and survives project reload', () {
    final rows = [
      scene([
        subject('Laptop', 0),
        subject('Server', 300),
        subject('file', 150),
      ]),
    ];
    final script = VideoScript.parse({
      'voice': 'Majed',
      'title': 'test',
      'scenes': [
        [
          {'text': 'الخادم', 'layers': 2},
          {'text': 'تنتقل الصورة من العميل إلى الخادم', 'layers': 1},
        ],
      ],
    }, rows);
    final result = directBoard(
      VideoStoryboard().build(DoodleProject(), rows),
      rows,
      script,
    );
    expect(result.plan.single['line'], 2);
    final g = DoodleProject.decode(result.project.encode())
        .scenes
        .single
        .graphics;
    expect(g.last.route, (g.first.id, g[1].id));
  });
  test('no carry across a gap, a style change or ambiguous matches', () {
    final a = subject('computer', 0);
    final rows = [
      scene([a]),
      scene([a, a]),
      scene([a]),
      scene([
        {...a, 'color': '#ff0000'},
      ]),
      scene([subject('Server', 200)]),
      scene([a]),
    ];
    expect(
      directBoard(
        VideoStoryboard().build(DoodleProject(), rows),
        rows,
        null,
      ).plan,
      isEmpty,
    );
  });
  for (final enabled in [true, false]) {
    test('MCP continuity $enabled preserves timing and Undo', () async {
      final source = DoodleProject();
      final session = await DesktopSession.open(
        access: EditAccess.full,
        project: source,
      );
      final ctx = (await session.call(
        'get_editor_context',
      ))['structuredContent'];
      final row = scene([subject('Laptop', 0)]);
      final response = await session.call(
        'create_video',
        args: {
          'snapshotId': ctx['snapshotId'],
          'autoDirection': enabled,
          'scenes': [row, row],
        },
      );
      final result = response['structuredContent'];
      expect(result['status'], 'applied');
      expect(result.containsKey('directionPlan'), enabled);
      final project = DoodleProject.decode(
        session.editor.state.project.encode(),
      );
      final last = await ScenePlan.build(
        project.scenes.last,
        project.settings,
        session.editor.artworks,
      );
      expect(last.graphics.length, enabled ? 1 : 2);
      expect(last.graphics.last.playbackEnd, closeTo(3, 1e-6));
      expect(last.graphics.first.graphic.carried, enabled);
      if (enabled) {
        expect(
          DoodleRenderer.drawingInterval(project.settings, last.graphics.first),
          isNull,
        );
      }
      session.editor.undo();
      expect(session.editor.state.project.toJson(), source.toJson());
    }, skip: !Platform.isMacOS);
  }
}
