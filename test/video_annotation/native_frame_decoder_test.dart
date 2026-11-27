import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_frame_decoder.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_inspector.dart';

void main() {
  test('B-frame edit timeline matches decoded frames without encoder delay', () async {
    final root = Directory.current.path;
    final source = await NativeVideoInspector(
      executablePath:
          '$root/artifacts/video-annotation/native/worker-build/video-source-inspector',
    ).inspect('$root/test/fixtures/video_annotation/b-frame-edit-list.mp4').result;
    expect(source.duration, const Duration(seconds: 2));
    expect(source.firstPresentationTime, Duration.zero);
    expect(source.frameTicks.length, 60);
    final reader = await NativeVideoFrameDecoder(
      executablePath:
          '$root/artifacts/video-annotation/native/worker-build/video-frame-reader',
    ).open(source);
    try {
      // Every indexed frame must be readable at the edited presentation time,
      // including reordered B frames and the final frame before EOF.
      for (var index = 0; index < source.frameTicks.length; index++) {
        final frame = await reader.read(source.frameTicks[index]);
        expect(frame.time, source.frameTicks[index]);
        expect(
          source.frameTimes[index].inMicroseconds,
          (index * 1000000 / 30).round(),
        );
        expect(frame.width, 96);
        expect(frame.height, 64);
      }
    } finally {
      await reader.close();
    }
  }, skip: !const bool.fromEnvironment('VIDEO_NATIVE_TRACKING'));

  test('real sequential decoder matches inspected VFR source and reuses held image', () async {
    final root = Directory.current.path;
    final inspector = NativeVideoInspector(
      executablePath:
          '$root/artifacts/video-annotation/native/worker-build/video-source-inspector',
    );
    final source = await inspector
        .inspect('$root/artifacts/video-annotation/browser-scroll-01.mov')
        .result;
    final decoder = NativeVideoFrameDecoder(
      executablePath:
          '$root/artifacts/video-annotation/native/worker-build/video-frame-reader',
    );
    final reader = await decoder.open(source);
    try {
      final first = await reader.read(source.frameTicks.first);
      expect(first.width, source.width);
      expect(first.height, source.height);
      expect(first.rgba.length, source.width * source.height * 4);
      expect(first.rgba[3], 255);
      expect(() => first.rgba[0] = 0, throwsUnsupportedError);
      expect(await reader.read(source.frameTicks.first), same(first));
      final index = source.frameIndexAt(const Duration(seconds: 18));
      final next = await reader.read(source.frameTicks[index]);
      expect(next.time, source.frameTicks[index]);
      expect(next.rgba, isNot(equals(first.rgba)));
      await expectLater(
        reader.read(source.frameTicks.first),
        throwsArgumentError,
      );
      final last = await reader.read(source.frameTicks.last);
      expect(last.time, source.frameTicks.last);
      expect(last.rgba.length, first.rgba.length);
    } finally {
      final closing = reader.close();
      expect(reader.close(), same(closing));
      await closing;
    }
    await expectLater(reader.read(source.frameTicks.first), throwsStateError);
  }, skip: !const bool.fromEnvironment('VIDEO_NATIVE_TRACKING'));
}
