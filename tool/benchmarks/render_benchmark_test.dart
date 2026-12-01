import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('record reproducible Flutter raster benchmark', () async {
    final rows = <Map<String, Object>>[];
    for (final count in [10, 100, 300]) {
      final art = ArtworkStore();
      final timer = Stopwatch()..start();
      try {
        final plan = await ProjectPlan.build(
          DoodleProject(
            settings: const ProjectSettings(hand: 4),
            scenes: [
              Scene(
                graphics: [
                  for (var i = 0; i < count; i++)
                    Graphic(
                      svg:
                          '<svg width="100" height="100"><path d="M10 90 C10 ${10 + i % 20} 90 10 90 90 Z" fill="#0052D4"/></svg>',
                      x: (i % 20) * 45.0,
                      y: (i ~/ 20) * 30.0,
                      width: 40,
                      height: 30,
                      duration: .1,
                    ),
                ],
              ),
            ],
          ),
          art,
        );
        final buildMs = timer.elapsedMicroseconds / 1000;
        final renderer = DoodleRenderer(art), frameMs = <double>[];
        for (var i = 0; i < 12; i++) {
          timer.reset();
          final frame = await renderer.frame(
            plan,
            plan.duration * (.5 + i / 24),
          );
          frame.dispose();
          if (i >= 2) frameMs.add(timer.elapsedMicroseconds / 1000);
        }
        frameMs.sort();
        rows.add({
          'graphics': count,
          'planBuildMs': buildMs,
          'medianFrameMs': frameMs[frameMs.length ~/ 2],
          'maxFrameMs': frameMs.last,
          'residentBytes': ProcessInfo.currentRss,
        });
      } finally {
        await art.dispose();
      }
    }
    final output = File('artifacts/render-benchmark-014.json');
    await output.parent.create(recursive: true);
    await output.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'mode': 'flutter test raster 1920x1080; not release benchmark or WPF comparison',
        'samples': rows,
      }),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
