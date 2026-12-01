import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_waveform.dart';

void main() {
  testWidgets('unchanged audio survives reconstructed timeline regions', (
    tester,
  ) async {
    var decodes = 0;
    final repository = WaveformRepository(
      decode: (_) async {
        decodes++;
        return Waveform([0, .2, .9, .4, 0, .7, 1, .1], 4);
      },
    );
    const clip = AudioClip(
      name: 'voice',
      data: 'source',
      trimStart: .5,
      trimEnd: 3.5,
    );
    Future<CustomPainter> mount(
      AudioRegion region, {
      Color color = Colors.blue,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 240,
              height: 60,
              child: AudioWaveform(
                region: region,
                repository: repository,
                color: color,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byType(AudioWaveform),
              matching: find.byType(CustomPaint),
            ),
          )
          .painter!;
    }

    final original = await mount(
      const AudioRegion(clip, start: 2, duration: 5, loop: true),
    );
    final rebuilt = await mount(
      AudioRegion(clip, start: 2, duration: 5, loop: true),
    );
    expect(
      rebuilt.shouldRepaint(original),
      isFalse,
      reason: 'graphic order edits reconstruct regions without changing audio',
    );
    final moved = await mount(
      AudioRegion(clip, start: 12, duration: 5, loop: true),
    );
    expect(
      moved.shouldRepaint(original),
      isFalse,
      reason: 'absolute timeline placement does not change source peaks',
    );
    for (final region in [
      const AudioRegion(clip, start: 2, duration: 4, loop: true),
      const AudioRegion(clip, start: 2, duration: 5),
      const AudioRegion(
        AudioClip(name: 'voice', data: 'source', volume: .4),
        start: 2,
        duration: 5,
        loop: true,
      ),
      const AudioRegion(
        AudioClip(name: 'voice', data: 'source', trimStart: 1),
        start: 2,
        duration: 5,
        loop: true,
      ),
    ]) {
      expect((await mount(region)).shouldRepaint(original), isTrue);
    }
    expect(
      (await mount(
        const AudioRegion(clip, start: 2, duration: 5, loop: true),
        color: Colors.red,
      )).shouldRepaint(original),
      isTrue,
    );
    expect(decodes, 1);
    final boundary = tester.renderObject<RenderObject>(
      find.descendant(
        of: find.byType(AudioWaveform),
        matching: find.byType(RepaintBoundary),
      ),
    );
    expect(boundary.isRepaintBoundary, isTrue);
  });

  testWidgets('trim loop silence volume and resize retain waveform pixels', (
    tester,
  ) async {
    final repository = WaveformRepository(
      decode: (_) async => Waveform([0, .2, .9, .4, 0, .7, 1, .1], 4),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: const ValueKey('wave-oracle'),
            child: ColoredBox(
              color: Colors.white,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (width, volume, loop) in [
                    (240.0, 1.0, false),
                    (320.0, .4, true),
                    (160.0, 0.0, true),
                  ])
                    SizedBox(
                      width: width,
                      height: 60,
                      child: AudioWaveform(
                        repository: repository,
                        color: Colors.blue,
                        region: AudioRegion(
                          AudioClip(
                            name: 'voice',
                            data: 'source',
                            trimStart: .5,
                            trimEnd: 3.5,
                            volume: volume,
                          ),
                          start: 2,
                          duration: 5,
                          loop: loop,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byKey(const ValueKey('wave-oracle')),
      matchesGoldenFile('goldens/waveform-paint-contract.png'),
    );
  });
}
