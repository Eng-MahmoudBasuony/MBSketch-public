import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/media/waveform_decoder_io.dart';

void main() {
  test('waveform preserves silence, peaks and partial final bucket', () {
    final samples = Float32List.fromList([0, 0, .2, -.8, double.nan, .5, .1]);
    final waveform = Waveform.fromPcm(samples, 4, peaksPerSecond: 2);
    expect(waveform.peaks, [0, closeTo(.8, .001), .5, closeTo(.1, .001)]);
    expect(waveform.duration, 1.75);
    expect(waveform.at(-1), 0);
    expect(waveform.at(2), 0);
    expect(() => waveform.peaks.add(1), throwsUnsupportedError);
  });
  test(
    'oversized waveform uses content cache without retaining encoded keys',
    () async {
      var decoded = 0;
      final repository = WaveformRepository(
        decode: (_) async {
          decoded++;
          return Waveform([.2], 1);
        },
      );
      final source = 'w' * (maxWaveformCacheBytes ~/ 2 + 10);
      final first = repository.load(source);
      expect(repository.load(source), same(first));
      final waveform = await first;
      final equalSource = String.fromCharCodes(source.codeUnits);
      expect(await repository.load(equalSource), same(waveform));
      expect(decoded, 1);
      await repository.load('another recording');
      await repository.load(source);
      expect(
        decoded,
        3,
        reason: 'oversized recording occupies the bounded cache alone',
      );
    },
  );
  test(
    'waveform failure releases pending source and remains a caller error',
    () async {
      final repository = WaveformRepository(
        decode: (_) async => throw StateError('decode failed'),
      );
      await expectLater(repository.load('bad'), throwsStateError);
      await expectLater(repository.load('bad'), throwsStateError);
    },
  );
  test('native decoder derives waveform duration and actual signal', () async {
    final dir = await Directory.systemTemp.createTemp('mbsketch-wave-test-');
    try {
      final path = '${dir.path}/tone.wav';
      final result = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'sine=frequency=10000:duration=1',
        '-y',
        path,
      ]);
      expect(result.exitCode, 0);
      final wave = await decodeWaveform(
        base64Encode(await File(path).readAsBytes()),
      );
      expect(wave.duration, closeTo(1, .005));
      expect(wave.peaks.length, 50);
      expect(wave.peaks.every((p) => p > .05 && p < .3), isTrue);
    } finally {
      await dir.delete(recursive: true);
    }
  }, skip: !const bool.fromEnvironment('NATIVE_EXPORT_TEST'));
  for (final source in ['small', 'x' * (2 * 1024 * 1024 + 1)]) {
    test(
      'transient waveform failure can retry ${source.length} encoded units',
      () async {
        var calls = 0;
        final result = Waveform([.4], 1);
        final repository = WaveformRepository(
          decode: (_) async {
            if (++calls == 1) throw StateError('transient decoder failure');
            return result;
          },
        );
        await expectLater(repository.load(source), throwsStateError);
        expect(await repository.load(source), same(result));
        expect(await repository.load(source), same(result));
        expect(calls, 2);
      },
    );
  }
  test(
    'late failed eviction cannot evict a newer decode for the same key',
    () async {
      final first = Completer<Waveform>(), second = Completer<Waveform>();
      var targetCalls = 0;
      final repository = WaveformRepository(
        decode: (source) {
          if (source == 'target') {
            return ++targetCalls == 1 ? first.future : second.future;
          }
          return Future.value(Waveform([], 0));
        },
      );
      final old = repository.load('target');
      final failed = expectLater(old, throwsStateError);
      for (var i = 0; i < maxWaveformCacheEntries; i++) {
        await repository.load('other $i');
      }
      final current = repository.load('target');
      first.completeError(StateError('old request failed'));
      await failed;
      expect(repository.load('target'), same(current));
      final result = Waveform([.6], 1);
      second.complete(result);
      expect(await current, same(result));
      expect(targetCalls, 2);
    },
  );
}
