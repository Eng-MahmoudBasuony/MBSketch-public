import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/grip_track.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/data/production/verification/export_verification.dart';
import 'package:mbsketch/features/automation/data/production/video_delivery.dart';
import 'package:mbsketch/features/automation/domain/auto_fix/occlusion_check.dart';
import 'package:mbsketch/features/automation/domain/auto_fix/repair_engine.dart';
import 'package:mbsketch/features/automation/domain/editor_edits.dart';
import 'package:mbsketch/features/automation/domain/quality/video_review.dart';

import 'desktop_session.dart';
import 'export_fixture.dart';
import 'quality_cases.dart';
import 'quality_storyboard.dart';

const _output = String.fromEnvironment('QUALITY_BENCH');
bool _current() => true;

Map _data(Map result) {
  expect(result['isError'], isNot(true), reason: result.toString());
  return result['structuredContent'] as Map;
}

Future<ProjectPlan> _fixture(QualityCase sample, DesktopSession session) async {
  final ctx = _data(await session.call('get_editor_context'));
  _data(
    await session.call(
      'create_video',
      args: {'snapshotId': ctx['snapshotId'], ...sample.args},
    ),
  );
  final project = session.editor.state.project;
  final scene = project.scenes.single;
  expect(scene.audioClips, isNotEmpty);
  final store = session.editor.artworks;
  final base = await ProjectPlan.build(project, store);
  final t = base.duration - scene.holdDuration + .1;
  final input = switch (sample) {
    QualityCase.orbit => scene.copyWith(
      sourceJson: {...scene.sourceJson, predictiveGripKey: true},
      cameras: [
        CameraMove(start: t, end: t + .6, toZoom: 1.35),
        CameraMove(start: t + 2, end: t + 2.7, fromZoom: 1.35, toZoom: 1),
      ],
    ),
    QualityCase.queue => scene.copyWith(
      graphics: [
        ...scene.graphics.take(scene.graphics.length - 1),
        scene.graphics.last.copyWith(x: 846),
      ],
    ),
    QualityCase.sound || QualityCase.rain => protectInk(scene)!,
  };
  return ProjectPlan.build(project.copyWith(scenes: [input]), store);
}

Future<Map> _export(ProjectPlan plan, ArtworkStore store, String path) async {
  final renderer = DoodleRenderer(store);
  final out = await deliverVideo(
    ExportService(),
    plan,
    renderer,
    (_) {},
    onCommitted: () {},
  );
  final file = await File(out['video']!).copy('$path.mp4');
  return verifyExport(plan, file.path, renderer, _current);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final f in [
      ('Noto Sans', 'NotoSans-Regular'),
      ('Noto Sans Arabic', 'NotoSansArabic'),
      ('Tajawal', 'Tajawal-Regular'),
    ]) {
      await (FontLoader(
        f.$1,
      )..addFont(rootBundle.load('assets/fonts/${f.$2}.ttf'))).load();
    }
  });
  for (final sample in QualityCase.values) {
    test(
      'blind quality pair ${sample.name}',
      () async {
        await useExportFolder();
        final dir = Directory('$_output/${sample.name}').absolute;
        expect(dir.existsSync(), isFalse);
        await dir.create(recursive: true);
        final session = await DesktopSession.open(
          access: EditAccess.full,
          project: DoodleProject(
            title: sample.name,
            settings: ProjectSettings(
              videoWidth: sample.width,
              videoHeight: sample.height,
              hand: 2,
            ),
          ),
        );
        final store = session.editor.artworks;
        await store.loadHands();
        final plan = await _fixture(sample, session);
        final review = await reviewVideo(plan, _current);
        final findings = (review['issues'] as List)
            .cast<Map<String, dynamic>>();
        final result = await prepareRepair(plan, store, findings, _current);
        final evidence = {
          'expected': sample.issue,
          'before': review,
          'after': result.after,
          'changes': result.changes,
          'frames': plan.exportClock.frameCount,
          'original': await _export(plan, store, '${dir.path}/original'),
          'draft': await _export(result.plan, store, '${dir.path}/draft'),
        };
        await File('${dir.path}/report.json')
            .writeAsString(jsonEncode(evidence));
        for (final key in ['original', 'draft']) {
          expect((evidence[key] as Map)['status'], 'clear');
        }
        expect(result.plan.exportClock.frameCount, plan.exportClock.frameCount);
        expect(result.plan.duration, plan.duration);
        expect(
          result.plan.project.scenes.single.audioClips,
          plan.project.scenes.single.audioClips,
        );
        expect(
          result.changes.map((x) => x['code']),
          sample.issue == null ? isEmpty : contains(sample.issue),
        );
        expect((result.after['counts'] as Map)['composition'], 0);
      },
      skip: _output.isEmpty || !Platform.isMacOS,
      timeout: const Timeout(Duration(minutes: 5)),
    );
  }
}
