import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:mbsketch/infrastructure/frame_pipe_transfer.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';

Future<void> main(List<String> args) async {
  final mode = args[1],
      encoder = Completer<void>(),
      cancellation = ExportCancellation();
  var stops = 0, pulls = 0, sourceCancelled = false;
  final source = StreamController<Uint8List>(
    onCancel: () {
      sourceCancelled = true;
    },
  );
  Stream<Uint8List> frames() async* {
    if ((mode == 'waiting_source' || mode == 'early_success_waiting')) {
      yield* source.stream;
      return;
    }
    if (mode == 'source_failure') throw StateError('source_failed');
    for (var n = 0; n < 4; n++) {
      pulls++;
      yield Uint8List(128 * 1024)..fillRange(0, 128 * 1024, n + 1);
    }
  }

  final input = stdin
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) {
        if (encoder.isCompleted) return;
        if (line == 'complete') encoder.complete();
        if (line == 'failed') {
          encoder.completeError(StateError('encoder_failed'));
        }
      });
  Timer? timer;
  if (mode.startsWith('cancel') || mode == 'waiting_source') {
    timer = Timer(const Duration(milliseconds: 40), cancellation.cancel);
  }
  if (mode.startsWith('codec_failure')) {
    timer = Timer(const Duration(milliseconds: 40), () {
      if (!encoder.isCompleted) {
        encoder.completeError(StateError('encoder_failed'));
      }
    });
  }
  if (mode == 'early_success') encoder.complete();
  if (mode == 'early_success_waiting') {
    timer = Timer(const Duration(milliseconds: 40), () {
      if (!encoder.isCompleted) encoder.complete();
    });
  }
  stdout.writeln('ready');
  String result = 'success';
  final watch = Stopwatch()..start();
  try {
    await transferEncodedFrames(
      pipe: args[0],
      frames: frames(),
      encoderCompletion: encoder.future,
      cancellation: cancellation,
      stopEncoder: () async {
        stops++;
        if (!encoder.isCompleted) encoder.completeError(ExportCancelled());
      },
    );
  } catch (e) {
    result = e.toString();
  }
  timer?.cancel();
  await input.cancel();
  await Future<void>.delayed(Duration.zero);
  stdout.writeln(
    jsonEncode({
      'mode': mode,
      'result': result,
      'stops': stops,
      'pulls': pulls,
      'sourceCancelled': sourceCancelled,
      'elapsedMs': watch.elapsedMilliseconds,
    }),
  );
}
