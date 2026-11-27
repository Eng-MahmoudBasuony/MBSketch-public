import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_frame_decoder.dart';

void main() {
  for (final fault in ['malformed', 'oversized', 'truncated', 'hang']) {
    test(
      'decoder fails closed and releases its process after $fault',
      () async {
        final directory = await Directory.systemTemp.createTemp(
          'video-decoder-contract-',
        );
        final executable = '${directory.path}/peer';
        await File('test/fixtures/video_annotation/frame_reader_faults.py')
            .copy(executable);
        final chmod = await Process.run('chmod', ['+x', executable]);
        expect(chmod.exitCode, 0);
        final source = VideoSource(
          path: fault,
          fingerprint: 'fixture',
          width: 100,
          height: 100,
          duration: const Duration(seconds: 1),
          frameTimes: [Duration.zero],
        );
        final decoder = NativeVideoFrameDecoder(executablePath: executable);
        final reader = await decoder.open(source);
        try {
          final read = reader.read(source.frameTicks.first);
          final result = expectLater(
            read,
            throwsA(
              fault == 'malformed' || fault == 'oversized'
                  ? isA<FormatException>()
                  : isA<StateError>(),
            ),
          );
          if (fault == 'hang') {
            await Future<void>.delayed(const Duration(milliseconds: 30));
            final watch = Stopwatch()..start();
            await reader.close();
            expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
          }
          await result;
          await expectLater(
            reader.read(source.frameTicks.first),
            throwsStateError,
          );
        } finally {
          await reader.close();
          await directory.delete(recursive: true);
        }
      },
      skip: Platform.isWindows,
    );
  }
}
