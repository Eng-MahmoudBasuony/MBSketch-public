import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/local_trace_svg.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/export_service.dart';

/// Synthetic offscreen-lifetime diagnosis only. No user document, font, helper
/// or image service is opened. The optional export uses the real bundled codec
/// and writes only its newly generated small MP4 into the app's temporary area.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Future<void> probe(WidgetTester? tester) async {
    final watch = Stopwatch()..start();
    final store = ArtworkStore();
    var liveImages = 0, createdImages = 0, disposedImages = 0;
    final priorCreated = ui.Image.onCreate, priorDisposed = ui.Image.onDispose;
    ui.Image.onCreate = (image) {
      liveImages++;
      createdImages++;
      priorCreated?.call(image);
    };
    ui.Image.onDispose = (image) {
      liveImages--;
      disposedImages++;
      priorDisposed?.call(image);
    };
    Future<void> checkpoint(String stage, [int frames = 0]) async {
      debugPrint(
        'GPU_LIFETIME ${jsonEncode({
          'pid': pid,
          'stage': stage,
          'frames': frames,
          'elapsedMs': watch.elapsedMilliseconds,
          'rssBytes': ProcessInfo.currentRss,
          'liveImages': liveImages,
          'createdImages': createdImages,
          'disposedImages': disposedImages,
          if (stage == 'before-preparation') 'engineSwitches': {for (final key in Platform.environment.keys)
              if (key.startsWith('FLUTTER_ENGINE_SWITCH')) key: Platform.environment[key]},
        })}',
      );
      // A short observation window; this does not request a framework frame or
      // change the production renderer's scheduling/cleanup policy.
      await Future<void>.delayed(const Duration(milliseconds: 600));
    }

    try {
      const frameCount = int.fromEnvironment(
        'GPU_LIFETIME_FRAMES',
        defaultValue: 24,
      );
      expect(frameCount, inInclusiveRange(1, 96));
      await checkpoint('before-preparation');
      const width = 320, height = 180, pathCount = 24000;
      final color = StringBuffer(
        '<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="$height" '
        'data-mbsketch-color-trace="pixel-boundary-v1">',
      );
      for (var n = 0; n < pathCount; n++) {
        final x = n % 300 + 10, y = n ~/ 300 * 2 + 10;
        color.write('<path fill="#182838" d="M$x $y h1 v1 h-1 Z"/>');
      }
      color.write('</svg>');
      final svg = combineLocalTrace({
        'color': color.toString(),
        'pen': '<svg><path d="M10 10H310V170H10Z"/></svg>',
        'reveal': contourPaintReveal,
      });
      final graphic = Graphic(
        svg: svg,
        width: width.toDouble(),
        height: height.toDouble(),
        duration: 1,
      );
      final project = DoodleProject(
        settings: const ProjectSettings(
          videoWidth: 320,
          videoHeight: 180,
          hand: 4,
          showBrand: false,
        ),
        scenes: [
          Scene(graphics: [graphic]),
        ],
      );
      final plan = await ProjectPlan.build(project, store);
      expect(
        plan.segments.single.plan.graphics.single.artwork.contourReveal,
        isNotNull,
      );
      await checkpoint('after-preparation');
      final renderer = DoodleRenderer(store);
      for (var n = 0; n < frameCount; n++) {
        if (watch.elapsed > const Duration(seconds: 20)) {
          throw StateError('Synthetic GPU probe deadline');
        }
        final image = await renderer.frame(plan, .5);
        try {
          final bytes = await image.toByteData(
            format: ui.ImageByteFormat.rawStraightRgba,
          );
          expect(bytes!.lengthInBytes, width * height * 4);
        } finally {
          image.dispose();
        }
        if ((n + 1) % 8 == 0) await checkpoint('after-frames', n + 1);
      }
      if (tester != null) {
        await tester
            .pumpWidget(
              const SizedBox.expand(
                child: ColoredBox(color: ui.Color(0xffffffff)),
              ),
            )
            .timeout(const Duration(seconds: 3));
        await checkpoint('after-presented-frame', frameCount);
      }
      if (const bool.fromEnvironment('GPU_LIFETIME_EXPORT')) {
        expect(
          const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
          false,
          reason:
              'This probe must use bundled FFmpegKit, not the CLI test path.',
        );
        await checkpoint('before-bundled-export', frameCount);
        final export = ExportService();
        try {
          final bytes = await export
              .mp4(plan, renderer, (_) {})
              .timeout(
                const Duration(seconds: 10),
                onTimeout: () {
                  export.cancelled = true;
                  throw TimeoutException('Bounded bundled export deadline');
                },
              );
          final directory = await Directory(
            '${(await getTemporaryDirectory()).path}/mbsketch-native-gpu-proof',
          ).create(recursive: true);
          final file = File(
            '${directory.path}/proof-${DateTime.now().microsecondsSinceEpoch}.mp4',
          );
          await file.writeAsBytes(bytes, flush: true);
          expect(bytes.length, greaterThan(100));
          expect(ascii.decode(bytes.sublist(4, 8)), 'ftyp');
          debugPrint(
            'GPU_EXPORT ${jsonEncode({
              'path': file.path,
              'bytes': bytes.length,
              'expectedFrames': exportFrameCount(plan),
              'fps': plan.project.settings.videoRate.fps,
              'size': [320, 180],
              'bundledEncoder': true,
              'syntheticSource': true,
              'nativePID': pid,
            })}',
          );
        } finally {
          export.cancelled = true;
        }
        await checkpoint('after-bundled-export', frameCount);
      }
      await store.dispose();
      await checkpoint('after-dispose', frameCount);
      expect(liveImages, 0);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      await checkpoint('after-idle', frameCount);
    } finally {
      await store.dispose();
      ui.Image.onCreate = priorCreated;
      ui.Image.onDispose = priorDisposed;
    }
  }

  const enabled = bool.fromEnvironment('GPU_LIFETIME_PROBE');
  if (const bool.fromEnvironment('GPU_LIFETIME_PRESENT_FRAME')) {
    // A presented-frame control must use WidgetTester.pumpWidget: plain test()
    // does not own LiveTestWidgetsFlutterBinding's expected-frame lifecycle.
    testWidgets(
      'bounded native contour lifetime with a presented-frame control',
      probe,
      timeout: const Timeout(Duration(seconds: 25)),
      skip: !enabled,
    );
  } else {
    test(
      'bounded native offscreen contour lifetime',
      () => probe(null),
      timeout: const Timeout(Duration(seconds: 25)),
      skip: !enabled,
    );
  }
}
