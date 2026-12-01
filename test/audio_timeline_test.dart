import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';

void main() {
  test(
    'drawing envelopes bound audio batches without changing ordinary clips',
    () {
      const clip = AudioClip(
        name: 'voice',
        data: '',
        trimStart: 2,
        trimEnd: 3,
        volume: .5,
      );
      const ordinary = AudioRegion(clip, start: 1, duration: 1);
      expect(
        ordinary.filter(0),
        '[0:a]atrim=start=2.0:end=3.0,asetpts=PTS-STARTPTS,aresample=48000,'
        'atrim=duration=1.0,volume=0.5,adelay=1000:all=1[a0]',
      );
      const gated = AudioRegion(
        clip,
        start: 1,
        duration: 1,
        drawingWindows: [(.2, .4)],
      );
      expect(gated.filter(0), contains('asetnsamples=n=256:p=0,volume=0.5'));
      expect(gated.gain(.4), 0);
      expect(gated.sourceTime(1.3), closeTo(2.3, 1e-9));
    },
  );

  ProjectPlan fixture({double firstDuration = 1, double transition = .5}) {
    const voice = AudioClip(name: 'voice.wav', data: '', trimStart: 2);
    final project = DoodleProject(
      scenes: [
        Scene(voiceover: voice),
        Scene(voiceover: voice),
      ],
    );
    return ProjectPlan(project, [
      SceneSegment(
        ScenePlan(project.scenes[0], [], firstDuration),
        0,
        0,
        Transition.none,
      ),
      SceneSegment(
        ScenePlan(project.scenes[1], [], 1),
        firstDuration,
        transition,
        Transition.crossfade,
      ),
    ], firstDuration + transition + 1);
  }

  test('export voice covers transition and final hold; preview does not', () {
    final plan = fixture();
    final regions = resolveAudioRegions(plan, forExport: true);
    expect(regions[0].duration, 1.5);
    expect(regions[0].sourceTime(1.25), 3.25);
    expect(regions[0].sourceTime(1.5), isNull);
    expect(regions[1].start, 1.5);
    expect(regions[1].duration, 1.5);
    expect(regions[1].sourceTime(2.75), 3.25);
    expect(regions[1].sourceTime(3), isNull);
    final preview = resolveAudioRegions(plan);
    expect(preview[0].sourceTime(1.25), isNull);
    expect(preview[1].sourceTime(2.75), isNull);
  });
  test('rounded audio boundaries exactly abut next voice and video end', () {
    final plan = fixture(firstDuration: .05, transition: .05);
    final regions = resolveAudioRegions(plan, forExport: true);
    expect(regions[0].duration, 4 / 30);
    expect(regions[1].start, regions[0].duration);
    expect(regions[1].start + regions[1].duration, exportFrameCount(plan) / 30);
    expect(exportFrameCount(plan), exportSamples(plan).length);
    final zero = fixture(firstDuration: 0, transition: 0);
    expect(exportFrameCount(zero), exportSamples(zero).length);
    expect(resolveAudioRegions(zero, forExport: true)[0].duration, 1 / 30);
  });
  test('explicit voice trim ends before transition and is never looped', () {
    const region = AudioRegion(
      AudioClip(name: 'voice', data: '', trimStart: 2, trimEnd: 2.5),
      start: 0,
      duration: 1.5,
    );
    expect(region.sourceTime(.49), closeTo(2.49, 1e-9));
    expect(region.sourceTime(.5), isNull);
    expect(region.loop, isFalse);
  });
  test(
    'preview loops only the trimmed interval and stops voice at its end',
    () {
      const clip = AudioClip(name: 'test', data: '', trimStart: 2, trimEnd: 4);
      const music = AudioRegion(clip, start: 0, duration: 10, loop: true);
      const voice = AudioRegion(clip, start: 3, duration: 6);
      expect(music.sourceTime(3), 3);
      expect(music.sourceTime(4), 2);
      expect(music.sourceTime(10), isNull);
      expect(voice.sourceTime(2), isNull);
      expect(voice.sourceTime(4), 3);
      expect(voice.sourceTime(5), isNull);
      expect(music.sourceTime(0, naturalDuration: 1), isNull);
    },
  );
  test('encoded narration continues across transition without overlapping next voice', () async {
    final regions = resolveAudioRegions(fixture(), forExport: true);
    final dir = await Directory.systemTemp.createTemp(
      'mbsketch-voice-boundary-',
    );
    try {
      final output = '${dir.path}/voice.f32';
      final result = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'anullsrc',
        '-f',
        'lavfi',
        '-i',
        'aevalsrc=0.25:s=48000:d=5',
        '-f',
        'lavfi',
        '-i',
        'aevalsrc=0.5:s=48000:d=5',
        '-filter_complex',
        audioMixFilter(regions),
        '-map',
        '[aout]',
        '-ac',
        '1',
        '-f',
        'f32le',
        output,
      ]);
      expect(result.exitCode, 0, reason: '${result.stderr}');
      final bytes = await File(output).readAsBytes();
      expect(bytes.length ~/ 4, 3 * 48000);
      final data = ByteData.sublistView(bytes);
      for (final time in [.2, 1.25, 1.49, 1.51, 1.75, 2.75]) {
        expect(
          data.getFloat32((time * 48000).round() * 4, Endian.little),
          closeTo(time < 1.5 ? .125 : .5, .001),
          reason: 'At $time seconds',
        );
      }
    } finally {
      await dir.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
  test(
    'FFmpeg repeats trimmed music without reintroducing excluded samples',
    () async {
      final dir = await Directory.systemTemp.createTemp('mbsketch-audio-test-');
      try {
        // Silence, tone, silence: only the middle second may be heard in every loop.
        final samples = Float32List(48000 * 3);
        for (var i = 48000; i < 96000; i++) {
          samples[i] = .25;
        }
        final source = File('${dir.path}/input.f32');
        await source.writeAsBytes(samples.buffer.asUint8List());
        final wav = '${dir.path}/input.wav';
        final convert = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'f32le',
          '-ar',
          '48000',
          '-ac',
          '1',
          '-i',
          source.path,
          wav,
        ]);
        expect(convert.exitCode, 0, reason: '${convert.stderr}');
        final clip = AudioClip(
          name: 'test.wav',
          data: base64Encode(await File(wav).readAsBytes()),
          trimStart: 1,
          trimEnd: 2,
        );
        final output = '${dir.path}/out.f32';
        final result = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'lavfi',
          '-i',
          'anullsrc',
          '-i',
          wav,
          '-filter_complex',
          audioMixFilter([
            AudioRegion(clip, start: 0, duration: 3.5, loop: true),
          ]),
          '-map',
          '[aout]',
          '-ac',
          '1',
          '-f',
          'f32le',
          output,
        ]);
        expect(result.exitCode, 0, reason: '${result.stderr}');
        final bytes = await File(output).readAsBytes();
        final data = ByteData.sublistView(bytes);
        expect(bytes.length ~/ 4, 168000);
        for (final second in [.2, 1.2, 2.2, 3.2]) {
          expect(
            data.getFloat32((second * 48000).round() * 4, Endian.little),
            closeTo(.25, .001),
          );
        }
      } finally {
        await dir.delete(recursive: true);
      }
    },
    skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'),
  );
}
