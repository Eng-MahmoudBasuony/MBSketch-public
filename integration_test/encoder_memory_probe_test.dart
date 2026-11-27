import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:mbsketch/infrastructure/ffmpeg_frame_pipe.dart';

/// Isolates native codec allocations from artwork, GPU snapshots and user media.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  test(
    'bounded bundled codec resolution comparison',
    () async {
      FFmpegKitConfig.enableLogCallback((log) {
        final message = log.getMessage();
        if (message.contains('options:') || message.contains('threads=')) {
          debugPrint('ENCODER_OPTIONS $message');
        }
      });
      try {
        for (final width in [640, 1920]) {
          final height = width * 9 ~/ 16;
          final bytes = Uint8List(width * height * 4);
          for (var n = 0; n < bytes.length; n += 4) {
            bytes[n] = 240;
            bytes[n + 1] = 240;
            bytes[n + 2] = 235;
            bytes[n + 3] = 255;
          }
          void checkpoint(String stage, int frames) => debugPrint(
            'ENCODER_MEMORY ${jsonEncode({'stage': '$width-$stage', 'frames': frames, 'pid': pid, 'rssBytes': ProcessInfo.currentRss})}',
          );
          Stream<Uint8List> frames() async* {
            for (var frame = 1; frame <= 64; frame++) {
              yield bytes;
              if (frame % 8 == 0) {
                checkpoint('input', frame);
                await Future<void>.delayed(const Duration(milliseconds: 600));
              }
            }
          }

          final directory = await getTemporaryDirectory();
          final path =
              '${directory.path}/encoder-$width-${DateTime.now().microsecondsSinceEpoch}.mp4';
          checkpoint('before', 0);
          await Future<void>.delayed(const Duration(milliseconds: 600));
          await encodeFramesWithBundledFfmpeg(
            [
              '-hide_banner',
              '-nostats',
              '-loglevel',
              'info',
              '-y',
              '-f',
              'rawvideo',
              '-pixel_format',
              'rgba',
              '-video_size',
              '${width}x$height',
              '-framerate',
              '30',
              '-i',
              'pipe:0',
              '-c:v',
              'libx264',
              '-preset',
              'veryfast',
              '-pix_fmt',
              'yuv420p',
              '-movflags',
              '+faststart',
              path,
            ],
            frames(),
            null,
          ).timeout(const Duration(seconds: 20));
          expect(await File(path).length(), greaterThan(100));
          checkpoint('after', 64);
          await Future<void>.delayed(const Duration(milliseconds: 600));
        }
      } finally {
        FFmpegKitConfig.enableLogCallback(null);
      }
    },
    timeout: const Timeout(Duration(seconds: 45)),
    skip: !const bool.fromEnvironment('ENCODER_MEMORY_PROBE'),
  );
}
