import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/automation/data/production/verification/export_verification.dart';

import 'shifted_audio_cases.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const native = bool.fromEnvironment('NATIVE_EXPORT_TEST');
  const fixture = String.fromEnvironment('VERIFY_NARRATED_EXPORT');
  late Directory dir;
  late ArtworkStore store;
  late DoodleRenderer renderer;
  late ProjectPlan plan;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('verify export ');
    addTearDown(() => dir.delete(recursive: true));
    store = ArtworkStore();
    addTearDown(store.dispose);
    renderer = DoodleRenderer(store);
    plan = await ProjectPlan.build(
      DoodleProject(
        settings: const ProjectSettings(videoWidth: 320, videoHeight: 180),
        scenes: [Scene(holdDuration: 2)],
      ),
      store,
    );
  });

  test('missing artifacts and obsolete grants cannot pass', () async {
    final path = '${dir.path}/video.mp4';
    final missing = await verifyExport(plan, path, renderer, () => true);
    expect(missing['status'], 'warnings');
    final cancelled = await verifyExport(plan, path, renderer, () => false);
    expect(cancelled['reason'], 'stale');
  });

  test(
    'intentional white hold passes but black and truncated exports fail',
    () async {
      for (final color in ['white', 'black']) {
        final path = '${dir.path}/$color.mp4';
        final frames = plan.exportClock.frameCount - (color == 'white' ? 0 : 4);
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'lavfi',
          '-i',
          'color=$color:s=320x180:r=30',
          '-frames:v',
          '$frames',
          '-c:v',
          'libx264',
          path,
        ]);
        expect(result.exitCode, 0, reason: result.stderr.toString());
        final report = await verifyExport(plan, path, renderer, () => true);
        expect(report['decodedFrames'], frames, reason: report.toString());
        if (color == 'white') {
          expect(report['status'], 'clear', reason: report.toString());
        } else {
          final codes = (report['issues'] as List).map((e) => e['code']);
          expect(
            codes,
            containsAll([
              'unexpectedBlack',
              'frameCountMismatch',
              'durationMismatch',
            ]),
          );
        }
      }
    },
    skip: !native,
  );

  test(
    'optional narrated MP4 and its corresponding editable document',
    () async {
      for (final f in [
        ('Noto Sans', 'NotoSans-Regular'),
        ('Noto Sans Arabic', 'NotoSansArabic'),
        ('Tajawal', 'Tajawal-Regular'),
      ]) {
        await (FontLoader(
          f.$1,
        )..addFont(rootBundle.load('assets/fonts/${f.$2}.ttf'))).load();
      }
      final paths = jsonDecode(File(fixture).readAsStringSync());
      final project = DoodleProject.decode(
        File(paths['project']).readAsStringSync(),
      );
      await store.loadHands();
      final original = await ProjectPlan.build(project, store);
      final watch = Stopwatch()..start();
      final report = await verifyExport(
        original,
        paths['video'],
        renderer,
        () => true,
      );
      debugPrint(
        'Verification ${watch.elapsedMilliseconds}ms ${jsonEncode(report)}',
      );
      expect(report['status'], 'clear', reason: report.toString());
      expect(report['comparedFrames'], greaterThan(0));
      expect(
        report['checkedClips'],
        project.scenes.fold<int>(0, (n, s) => n + s.audioClips.length),
      );
      final video = paths['video'] as String;
      for (final (code, options) in shiftedAudioCases(video)) {
        final shifted = '${dir.path}/$code.mp4';
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          ...options,
          shifted,
        ]);
        expect(result.exitCode, 0, reason: result.stderr.toString());
        final broken = await verifyExport(
          original,
          shifted,
          renderer,
          () => true,
        );
        expect(
          (broken['issues'] as List).map((e) => e['code']),
          contains(code),
          reason: broken.toString(),
        );
      }
    },
    skip: !native || fixture.isEmpty,
  );
}
