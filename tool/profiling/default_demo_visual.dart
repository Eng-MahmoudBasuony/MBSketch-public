// QA-only native entrypoint. Uses the real default factory, hands, renderer and
// full production MP4 encoder. Writes only a newly owned application temp folder.
// flutter run -d macos --release -t tool/profiling/default_demo_visual.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:mbsketch/features/library/application/default_demo_project.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';
import 'package:path_provider/path_provider.dart';

import '../publication/pub_get_demo.dart';

final _status = ValueNotifier<String>('Preparing actual default demo…');

Future<void> main() async {
  try {
    await _run();
  } catch (error, stack) {
    stderr.writeln("Default demo QA failed: $error\n$stack");
    exit(1);
  }
}

Future<void> _run() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: ValueListenableBuilder<String>(
            valueListenable: _status,
            builder: (_, value, _) => Text(value, textAlign: TextAlign.center),
          ),
        ),
      ),
    ),
  );
  // Let the engine attach before rasterization; not part of measured rendering.
  await WidgetsBinding.instance.endOfFrame;
  final temp = await getTemporaryDirectory();
  final parent = await temp.create(recursive: true);
  final owned = await parent.createTemp('mbsketch-default-demo-visual-');
  final art = ArtworkStore();
  final report = <String, Object?>{
    'outputDirectory': owned.path,
    'releaseMode': const bool.fromEnvironment('dart.vm.product'),
    'scope': 'Actual default factory/shared renderer, bundled hands and full MP4 export; visual acceptance requires frame/video inspection.',
  };
  var code = 0;
  try {
    const pubDemo = bool.fromEnvironment('README_PUB_DEMO');
    final defaultProject = pubDemo
        ? await createPubGetDemo()
        : await createDefaultDemoProject();
    const handAsset = String.fromEnvironment('DEMO_HAND_ASSET');
    final handIndex = additionalHands.indexWhere(
      (hand) => hand.asset == handAsset,
    );
    if (handAsset.isNotEmpty && handIndex < 0) {
      throw ArgumentError.value(
        handAsset,
        'DEMO_HAND_ASSET',
        'Unknown drawing hand',
      );
    }
    final project = defaultProject.copyWith(
      settings: defaultProject.settings.copyWith(
        hand: handAsset.isEmpty ? null : handIndex + 6,
        videoWidth: 1920,
        videoHeight: 1080,
      ),
    );
    await art.loadHands();
    final plan = await ProjectPlan.build(project, art);
    final renderer = DoodleRenderer(art);
    final segment = plan.segments.single;
    final graphics = segment.plan.graphics;
    final first = graphics.singleWhere(
      (g) => g.graphic.name == (pubDemo ? "Manifest illustration" : "Dash"),
    );
    final second = graphics.singleWhere(
      (g) =>
          g.graphic.name ==
          (pubDemo ? "Lockfile illustration" : "Flutter logo"),
    );
    final samples = <String, double>{
      'before': 0,
      'before-dash': segment.contentStart + first.start,
      'mid-dash': segment.contentStart + first.start + first.duration * .5,
      'mid-flutter': segment.contentStart + second.start + second.duration * .5,
      'final': plan.duration,
    };
    if (pubDemo) {
      final encoded = project.encode();
      if (DoodleProject.decode(encoded).encode() != encoded) {
        throw StateError('The editable sample did not survive a round trip.');
      }
      await File('${owned.path}/flutter-pub-get.mbsketch')
          .writeAsString(encoded);
    }
    final captures = <Map<String, Object?>>[];
    for (final sample in samples.entries) {
      _status.value = 'Capturing ${sample.key}…';
      final image = await renderer.frame(plan, sample.value);
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        if (data == null) throw StateError('PNG capture returned no data.');
        final file = File('${owned.path}/${sample.key}.png');
        await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
        captures.add({
          'label': sample.key,
          'timeSeconds': sample.value,
          'path': file.path,
        });
        stdout.writeln('DEFAULT_DEMO_FRAME=${file.path}');
      } finally {
        image.dispose();
      }
    }
    _status.value = 'Exporting full 1080p default animation…';
    final clock = Stopwatch()..start();
    final artifact = await ExportService().artifact(plan, renderer, (progress) {
      _status.value =
          'Exporting full default animation: ${(progress * 100).round()}%';
    }, format: 'mp4');
    final video = File('${owned.path}/default-demo-1080p.mp4');
    try {
      final path = artifact.filePath;
      if (path == null) {
        throw StateError('Native MP4 encoder returned no file.');
      }
      // Stream the owned encoder output into this probe's retained QA folder.
      await File(path).copy(video.path);
    } finally {
      await artifact.dispose();
    }
    clock.stop();
    report.addAll({
      'completed': true,
      'durationSeconds': plan.duration,
      'fps': project.settings.videoRate.fps,
      'width': 1920,
      'height': 1080,
      'hand': project.settings.hand,
      'loadedHandCount': art.hands.length,
      'captures': captures,
      'videoPath': video.path,
      'videoBytes': await video.length(),
      'videoSha256': (await sha256.bind(video.openRead()).single).toString(),
      'exportElapsedMicroseconds': clock.elapsedMicroseconds,
    });
    stdout.writeln('DEFAULT_DEMO_VIDEO=${video.path}');
  } catch (error, stack) {
    code = 1;
    report.addAll({'completed': false, 'error': '$error', 'stack': '$stack'});
  } finally {
    await art.dispose();
  }
  final reportFile = File('${owned.path}/report.json');
  await reportFile.writeAsString(
    const JsonEncoder.withIndent('  ').convert(report),
    flush: true,
  );
  stdout.writeln('DEFAULT_DEMO_REPORT=${reportFile.path}');
  stdout.writeln(jsonEncode(report));
  await stdout.flush();
  // Retain only this explicitly named QA output folder for host inspection.
  exit(code);
}
