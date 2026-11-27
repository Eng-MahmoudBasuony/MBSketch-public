import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/frame_pipe_transfer.dart';

void main() {
  for (final delayed in [false, true]) {
    test(
      'abort supplies EOF to a ${delayed ? 'not-yet-started' : 'waiting'} native FIFO reader',
      () async {
        final root = await Directory.systemTemp.createTemp(
          'export-abort-handshake-',
        );
        try {
          final pipe = '${root.path}/frames';
          final created = await Process.run('mkfifo', [pipe]);
          expect(created.exitCode, 0);
          var ended = false;
          final reading = () async {
            if (delayed) {
              await Future<void>.delayed(const Duration(milliseconds: 50));
            }
            final reader = await File(pipe).open();
            try {
              expect(await reader.read(1), isEmpty);
            } finally {
              await reader.close();
            }
            ended = true;
          }();
          await unblockCancelledEncoderPipe(pipe, reading);
          await reading;
          expect(ended, isTrue);
          expect(await FileSystemEntity.type(pipe), FileSystemEntityType.pipe);
        } finally {
          await root.delete(recursive: true);
        }
      },
      timeout: const Timeout(Duration(seconds: 5)),
    );
  }

  test(
    'an already completed session needs no writer or existing pipe',
    () async {
      await unblockCancelledEncoderPipe(
        '/nonexistent/completed/export',
        Future<void>.value(),
      );
    },
  );

  test(
    'handshake rejects a non-FIFO instead of polling invalid input forever',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'export-invalid-handshake-',
      );
      final done = Completer<void>();
      try {
        final ordinary = File('${root.path}/ordinary');
        await ordinary.writeAsString('protected');
        await expectLater(
          unblockCancelledEncoderPipe(ordinary.path, done.future),
          throwsA(isA<FileSystemException>()),
        );
        expect(await ordinary.readAsString(), 'protected');
      } finally {
        done.complete();
        await root.delete(recursive: true);
      }
    },
  );
}
