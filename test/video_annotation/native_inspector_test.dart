import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_inspector.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_store.dart';

void main() {
  test('metadata wire types and exact frame index are validated', () {
    final metadata = <String, dynamic>{
      'fingerprint': 'a' * 64,
      'width': 1080,
      'height': 1920,
      'durationUs': 100000,
      'originUs': -2000,
      'hasAudio': true,
      'frameTimesUs': [0, 13000, 41000],
      'frameTicks': [
        [-2000, 1000000],
        [11000, 1000000],
        [39000, 1000000],
      ],
    };
    final result = decodeVideoInspection(
      utf8.encode(jsonEncode(metadata)),
      '/video.mov',
    );
    expect(result.firstPresentationTime.inMicroseconds, -2000);
    expect(
      result.frameAt(const Duration(microseconds: 40000)).inMicroseconds,
      13000,
    );
    for (final mutation in <void Function(Map<String, dynamic>)>[
      (j) => j['fingerprint'] = 'unchecked',
      (j) => j['width'] = 1.5,
      (j) => j['hasAudio'] = 'yes',
      (j) => j['frameTimesUs'] = [0, 0],
      (j) => j['frameTimesUs'] = [0, 3.5],
    ]) {
      final changed = {...metadata};
      mutation(changed);
      expect(
        () => decodeVideoInspection(
          utf8.encode(jsonEncode(changed)),
          '/video.mov',
        ),
        throwsA(anyOf(isA<FormatException>(), isA<ArgumentError>())),
      );
    }
  });
  test('actual inspector matches decoded VFR PTS, hashes original and cancels', () async {
    final executable =
        '${Directory.current.path}/artifacts/video-annotation/native/worker-build/video-source-inspector';
    final video =
        '${Directory.current.path}/artifacts/video-annotation/browser-scroll-01.mov';
    final inspector = NativeVideoInspector(executablePath: executable);
    Future<Set<String>> temporaryFiles() async =>
        (await Directory.systemTemp
                .list()
                .where(
                  (item) => item.path
                      .split(Platform.pathSeparator)
                      .last
                      .startsWith('mbsketch-video-inspection-'),
                )
                .map((item) => item.path)
                .toList())
            .toSet();
    final before = await temporaryFiles();
    final result = await inspector.inspect(video).result;
    final tracking = jsonDecode(
      await File('artifacts/video-annotation/native-browser-01.json')
          .readAsString(),
    ) as Map;
    final expected = (tracking['samples'] as List).map(
      (s) => (s as Map)['timeUs'],
    );
    expect(result.frameTimes.map((t) => t.inMicroseconds), expected);
    expect(result.fingerprint, await fingerprintVideoFile(video));
    expect(result.width, 1182);
    expect(result.height, 960);
    final cancelled = inspector.inspect(video);
    final cancellation = expectLater(cancelled.result, throwsStateError);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    cancelled.cancel();
    cancelled.cancel();
    await cancellation;
    await expectLater(
      inspector.inspect('/missing-video.mov').result,
      throwsArgumentError,
    );
    expect(await temporaryFiles(), before);
  }, skip: !const bool.fromEnvironment('VIDEO_NATIVE_TRACKING'));
}
