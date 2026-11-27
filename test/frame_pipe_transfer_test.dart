import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/infrastructure/frame_pipe_transfer.dart';

void main() {
  late Directory directory;
  late String pipe;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('frame-pipe-test-');
    pipe = '${directory.path}/frames';
    final result = await Process.run('mkfifo', [pipe]);
    expect(result.exitCode, 0);
  });
  tearDown(() => directory.delete(recursive: true));

  Stream<Uint8List> frames() => Stream.fromIterable([
    for (var i = 1; i <= 4; i++)
      Uint8List(128 * 1024)..fillRange(0, 128 * 1024, i),
  ]);

  test(
    'normal transfer retains every frame byte and waits for encoder completion',
    () async {
      final bytes = BytesBuilder(copy: false);
      final reading = () async {
        final reader = await File(pipe).open();
        try {
          while (true) {
            final chunk = await reader.read(8192);
            if (chunk.isEmpty) break;
            bytes.add(chunk);
          }
        } finally {
          await reader.close();
        }
      }();
      var stops = 0;
      await transferEncodedFrames(
        pipe: pipe,
        frames: frames(),
        encoderCompletion: reading,
        stopEncoder: () async => stops++,
      ).timeout(const Duration(seconds: 2));
      expect(bytes.takeBytes(), [
        for (var i = 1; i <= 4; i++) ...List.filled(128 * 1024, i),
      ]);
      expect(stops, 0);
    },
  );

  for (final full in [false, true]) {
    for (final codecFailure in [false, true]) {
      test(
        '${codecFailure ? 'codec failure' : 'cancellation'} with ${full ? 'a full pipe' : 'no reader'} releases transfer',
        () async {
          // O_RDWR keeps this test reader open without consuming any bytes.
          final reader = full
              ? await File(pipe).open(mode: FileMode.write)
              : null;
          final cancellation = ExportCancellation(),
              encoding = Completer<void>();
          var stops = 0, pulled = 0;
          Stream<Uint8List> source() async* {
            pulled++;
            yield Uint8List(1024 * 1024);
            pulled++;
            yield Uint8List(1024 * 1024);
          }

          final timer = Timer(const Duration(milliseconds: 30), () {
            if (codecFailure) {
              encoding.completeError(StateError('codec failed'));
            } else {
              cancellation.cancel();
            }
          });
          try {
            await expectLater(
              transferEncodedFrames(
                pipe: pipe,
                frames: source(),
                encoderCompletion: encoding.future,
                cancellation: cancellation,
                stopEncoder: () async {
                  stops++;
                  if (!encoding.isCompleted) {
                    encoding.completeError(ExportCancelled());
                  }
                },
              ).timeout(const Duration(seconds: 1)),
              codecFailure ? throwsStateError : throwsA(isA<ExportCancelled>()),
            );
            expect(stops, codecFailure ? 0 : 1);
            expect(pulled, lessThanOrEqualTo(1));
          } finally {
            timer.cancel();
            await reader?.close();
          }
        },
      );
    }
  }

  test(
    'source failure remains primary when encoder cleanup also fails',
    () async {
      final reader = await File(pipe).open(mode: FileMode.write);
      final encoding = Completer<void>();
      var stops = 0;
      try {
        await expectLater(
          transferEncodedFrames(
            pipe: pipe,
            frames: Stream.error(StateError('original source failure')),
            encoderCompletion: encoding.future,
            stopEncoder: () async {
              stops++;
              throw StateError('cleanup failure');
            },
          ).timeout(const Duration(seconds: 1)),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              'original source failure',
            ),
          ),
        );
        expect(stops, 1);
      } finally {
        await reader.close();
        encoding.complete();
      }
    },
  );

  test(
    'successful codec completion before source EOF cancels a waiting producer',
    () async {
      final reader = await File(pipe).open(mode: FileMode.write);
      final encoding = Completer<void>();
      var sourceCancelled = false;
      final source = StreamController<Uint8List>(
        onCancel: () => sourceCancelled = true,
      );
      final timer = Timer(const Duration(milliseconds: 30), encoding.complete);
      try {
        await expectLater(
          transferEncodedFrames(
            pipe: pipe,
            frames: source.stream,
            encoderCompletion: encoding.future,
            stopEncoder: () async =>
                fail('Completed encoder must not be stopped again'),
          ).timeout(const Duration(seconds: 1)),
          throwsStateError,
        );
        await Future<void>.delayed(Duration.zero);
        expect(sourceCancelled, true);
      } finally {
        timer.cancel();
        await reader.close();
        await source.close();
      }
    },
  );

  test('cancel during a pending render returns, then the producer releases its delayed resource', () async {
    final reader = await File(pipe).open(mode: FileMode.write);
    final pending = Completer<Uint8List>(), encoding = Completer<void>();
    final cancellation = ExportCancellation();
    var released = false;
    Stream<Uint8List> source() async* {
      try {
        yield await pending.future;
      } finally {
        released = true;
      }
    }

    final timer = Timer(const Duration(milliseconds: 30), cancellation.cancel);
    try {
      await expectLater(
        transferEncodedFrames(
          pipe: pipe,
          frames: source(),
          encoderCompletion: encoding.future,
          cancellation: cancellation,
          stopEncoder: () async => encoding.completeError(ExportCancelled()),
        ).timeout(const Duration(seconds: 1)),
        throwsA(isA<ExportCancelled>()),
      );
      pending.complete(Uint8List(4));
      await Future<void>.delayed(Duration.zero);
      expect(released, true);
    } finally {
      timer.cancel();
      await reader.close();
    }
  });

  test('an already cancelled export never subscribes to its source', () async {
    final cancellation = ExportCancellation()..cancel();
    final source = StreamController<Uint8List>(
      onListen: () => fail('Unexpected source subscription'),
    );
    await expectLater(
      transferEncodedFrames(
        pipe: pipe,
        frames: source.stream,
        encoderCompletion: Completer<void>().future,
        stopEncoder: () async => fail('Unexpected encoder start'),
        cancellation: cancellation,
      ),
      throwsA(isA<ExportCancelled>()),
    );
    unawaited(source.close());
  });

  test('actual reader exit produces EPIPE in a bounded subprocess, without a codec failure callback', () async {
    final reader = await File(pipe).open(mode: FileMode.write);
    final process = await Process.start('dart', [
      '--disable-dart-dev',
      '--packages=${Directory.current.path}/.dart_tool/package_config.json',
      'test/support/frame_pipe_probe.dart',
      pipe,
      'consumer_exit',
    ]);
    final lines = StreamIterator(
      process.stdout.transform(utf8.decoder).transform(const LineSplitter()),
    );
    final errors = process.stderr.transform(utf8.decoder).join();
    final deadline = Timer(
      const Duration(seconds: 3),
      () => process.kill(ProcessSignal.sigkill),
    );
    var readerClosed = false;
    try {
      expect(await lines.moveNext(), true);
      expect(lines.current, 'ready');
      // Allow the child to fill the FIFO before closing its only reader.
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await reader.close();
      readerClosed = true;
      await process.stdin.close();
      expect(await lines.moveNext(), true);
      final result = jsonDecode(lines.current) as Map;
      expect(result['result'], contains('errno = 32'));
      expect(result['stops'], 1);
      expect(await process.exitCode, 0, reason: await errors);
    } finally {
      deadline.cancel();
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      await lines.cancel();
      if (!readerClosed) await reader.close();
    }
  });

  test(
    'an ordinary file is rejected without overwriting its contents',
    () async {
      final file = File('${directory.path}/keep.txt');
      await file.writeAsString('original');
      final encoding = Completer<void>();
      await expectLater(
        transferEncodedFrames(
          pipe: file.path,
          frames: frames(),
          encoderCompletion: encoding.future,
          stopEncoder: () async => encoding.completeError(ExportCancelled()),
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(await file.readAsString(), 'original');
    },
  );
}
