import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_export_publisher.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/application/video_export_work.dart';

import 'video_export_cubit_test.dart' show Output;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mbsketch/test-video-export-files');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final grant = {'token': 'selected-file-token', 'path': '/selected/video.mp4'};
  final receipt = {
    'path': '/selected/video.mp4',
    'bytes': 4096,
    'sha256': 'a' * 64,
  };
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'publication sends paths only and disposes its own grant after copy',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'destination' => grant,
          'copy' => receipt,
          _ => null,
        };
      });
      final publisher = NativeVideoExportPublisher(channel: channel),
          output = Output();
      final job = publisher.publish(output, 'video.mp4');
      expect(await job.result, '/selected/video.mp4');
      job.cancel();
      await Future<void>.delayed(Duration.zero);
      expect(calls.map((c) => c.method), [
        'destination',
        'copy',
        'disposeOwner',
      ]);
      final request = calls[1].arguments as Map;
      expect(request['sourcePath'], output.path);
      expect(request['token'], grant['token']);
      expect(request.keys, unorderedEquals(['owner', 'token', 'sourcePath']));
      expect(
        (calls.last.arguments as Map)['owner'],
        (calls.first.arguments as Map)['owner'],
      );
      expect(output.closes, 0);
      await publisher.close();
    },
  );
  test(
    'grant teardown failure retains the already committed output path',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'destination') return grant;
        if (call.method == 'copy') return receipt;
        if (call.method == 'disposeOwner') {
          throw PlatformException(code: 'teardown-failed');
        }
        return null;
      });
      final publisher = NativeVideoExportPublisher(channel: channel);
      await expectLater(
        publisher.publish(Output(), 'video.mp4').result,
        throwsA(
          isA<VideoExportPublicationFailure>()
              .having(
                (failure) => failure.committedPath,
                'committed path',
                '/selected/video.mp4',
              )
              .having(
                (failure) => failure.cause,
                'teardown cause',
                isA<PlatformException>(),
              ),
        ),
      );
      await publisher.close();
    },
  );

  test(
    'cancelled picker never copies or owns borrowed encoded output',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      final publisher = NativeVideoExportPublisher(channel: channel),
          output = Output();
      expect(await publisher.publish(output, 'video.mp4').result, isNull);
      expect(calls, ['destination', 'disposeOwner']);
      expect(output.closes, 0);
      await publisher.close();
    },
  );

  test(
    'close awaits cancelled native copy before releasing publication',
    () async {
      final copied = Completer<Object?>(), calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'destination') return grant;
        if (call.method == 'copy') return copied.future;
        return null;
      });
      final publisher = NativeVideoExportPublisher(channel: channel),
          output = Output();
      final job = publisher.publish(output, 'video.mp4');
      final failure = expectLater(job.result, throwsA(isA<ExportCancelled>()));
      await Future<void>.delayed(Duration.zero);
      var closed = false;
      final closing = publisher.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      expect(calls, ['destination', 'copy', 'cancel']);
      copied.completeError(PlatformException(code: 'export-cancelled'));
      await failure;
      await closing;
      expect(calls.last, 'disposeOwner');
      expect(output.closes, 0);
      expect(() => publisher.publish(output, 'later.mp4'), throwsStateError);
    },
  );

  test(
    'late cancellation cannot turn an atomic receipt into an absent file',
    () async {
      final copied = Completer<Object?>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'destination') return grant;
        if (call.method == 'copy') return copied.future;
        return null;
      });
      final publisher = NativeVideoExportPublisher(channel: channel);
      final job = publisher.publish(Output(), 'video.mp4');
      await Future<void>.delayed(Duration.zero);
      job.cancel();
      copied.complete(receipt);
      expect(await job.result, '/selected/video.mp4');
      await publisher.close();
    },
  );

  test(
    'changed destination and malformed receipts fail and release native grants',
    () async {
      for (final response in [
        {'path': '/different/video.mp4', 'bytes': 4096, 'sha256': 'a' * 64},
        {'path': '/selected/video.mp4', 'bytes': 0, 'sha256': 'a' * 64},
        {
          'path': '/selected/video.mp4',
          'bytes': 4096,
          'sha256': 'not-a-digest',
        },
      ]) {
        final calls = <String>[];
        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          if (call.method == 'destination') return grant;
          if (call.method == 'copy') return response;
          return null;
        });
        final publisher = NativeVideoExportPublisher(channel: channel);
        await expectLater(
          publisher.publish(Output(), 'video.mp4').result,
          throwsFormatException,
        );
        expect(calls.last, 'disposeOwner');
        await publisher.close();
      }
    },
  );
}
