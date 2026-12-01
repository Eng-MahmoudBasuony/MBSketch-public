import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_document.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_emphasis.dart';

void main() {
  test('build isolated dense audio and emphasis performance fixture', () async {
    final root = '${Directory.current.path}/artifacts/scene-sync';
    final source = DoodleProject.decode(
      await File('$root/hosted/hosted-source.mbsketch').readAsString(),
    );
    const columns = 12, rows = 8, pathSegments = 240;
    final targets = [
      for (var i = 0; i < columns * rows; i++)
        Graphic(
          id: 'performance-$i',
          name: 'Detailed $i',
          x: 20 + (i % columns) * 76,
          y: 52 + (i ~/ columns) * 56,
          width: 60,
          height: 24,
          duration: .55,
          svg:
              '<svg xmlns="http://www.w3.org/2000/svg" width="100" height="60">'
              '<rect x="1" y="1" width="98" height="58" rx="6" fill="white" stroke="black"/>'
              '<path d="M2 30 ${[for (var p = 1; p <= pathSegments; p++) 'L${p * 96 / pathSegments} ${30 + math.sin(p + i) * 24}'].join(' ')}" '
              'stroke="#2563eb" stroke-width="1" fill="none"/></svg>',
        ),
    ];
    final graphics = <Graphic>[
      Graphic(
        id: 'performance-title',
        text: 'أداء التشغيل — Detailed audio and pen fixture',
        x: 20,
        y: 5,
        width: 850,
        height: 30,
        fontSize: 20,
        duration: 1,
      ),
    ];
    for (final target in targets) {
      graphics.add(target);
      final i = targets.indexOf(target);
      if (i % 8 == 7) {
        final mark = const SyncEmphasisGeometry().generate(
          target: target,
          cue: SyncCue(
            id: 'performance-emphasis-$i',
            graphicId: target.id,
            start: 0,
            duration: .65,
            firstWord: 0,
            lastWord: 0,
            emphasis: SyncEmphasis.underline,
          ),
          neighbors: targets,
          canvas: source.settings.size,
          background: source.settings.backgroundColor,
        );
        expect(mark, isNotNull);
        graphics.add(mark!);
      }
    }
    final original = source.scenes.single;
    final end = original.audioClips
        .map((c) => c.start + c.duration)
        .reduce(math.max);
    final draw = graphics.fold<double>(0, (v, g) => v + g.delay + g.duration);
    final result = source.copyWith(
      title: 'Synchronization performance fixture',
      settings: source.settings.copyWith(hand: 4),
      scenes: [
        original.copyWith(
          graphics: graphics,
          cameras: [],
          holdDuration: math.max(0, end - draw),
        ),
      ],
    );
    await File('$root/large-audio-emphasis.mbsketch')
        .writeAsString(result.encode());
    expect(graphics.length, 109);
  }, skip: !const bool.fromEnvironment('SCENE_SYNC_FIXTURE'));
}
