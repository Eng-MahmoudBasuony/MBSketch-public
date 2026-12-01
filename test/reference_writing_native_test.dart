import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/paint_writing.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';
import 'package:mbsketch/features/reference_studio/data/native/reference_writing_native.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mbsketch/reference-writing');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final fixture = jsonDecode(
    File('test/fixtures/reference_writing/arabic_subtitle_recognition.json')
        .readAsStringSync(),
  );
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test(
    'oversized optional recognition preserves existing conversion capability',
    () async {
      var calls = 0;
      messenger.setMockMethodCallHandler(channel, (_) async {
        calls++;
        return fixture;
      });
      final result = await NativeReferenceWritingRecognizer().recognize(
        Uint8List(NativeReferenceWritingRecognizer.maximumPngBytes + 1),
      );
      expect(result, isEmpty);
      expect(calls, 0);
    },
  );

  test(
    'native recognition boundary validates output without persisting OCR text',
    () async {
      messenger.setMockMethodCallHandler(channel, (call) async => fixture);
      final result = await NativeReferenceWritingRecognizer().recognize(
        Uint8List(1),
      );
      expect(result, hasLength(1));
      expect(jsonEncode(paintWritingJson(result)), isNot(contains('علاقات')));
    },
  );

  test(
    'cancellation addresses own requests and rejects late success',
    () async {
      final active = <String, Completer<Object?>>{};
      final calls = <String>[];
      final started = Completer<void>();
      messenger.setMockMethodCallHandler(channel, (call) async {
        final id = (call.arguments as Map)['id'] as String;
        if (call.method == 'cancel') {
          calls.add(id);
          return null;
        }
        active[id] = Completer<Object?>();
        if (active.length == 2) started.complete();
        return active[id]!.future;
      });
      final first = NativeReferenceWritingRecognizer(),
          second = NativeReferenceWritingRecognizer();
      final firstResult = first.recognize(Uint8List(1));
      final rejected = expectLater(firstResult, throwsStateError);
      final secondResult = second.recognize(Uint8List(1));
      await started.future;
      await first.cancel();
      expect(calls, [active.keys.first]);
      for (final work in active.values) {
        work.complete(fixture);
      }
      await rejected;
      expect(await secondResult, hasLength(1));
    },
  );

  test('deadline cancels owned native work; late completion stays ignored', () {
    fakeAsync((time) {
      final pending = Completer<Object?>();
      var cancelled = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'cancel') {
          cancelled++;
          return null;
        }
        return pending.future;
      });
      Object? failure;
      var accepted = false;
      unawaited(
        NativeReferenceWritingRecognizer()
            .recognize(Uint8List(1))
            .then(
              (_) {
                accepted = true;
              },
              onError: (Object error) {
                failure = error;
              },
            ),
      );
      time.flushMicrotasks();
      time.elapse(NativeReferenceWritingRecognizer.recognitionTimeout);
      time.flushMicrotasks();
      expect(failure, isA<TimeoutException>());
      expect(cancelled, 1);
      pending.complete(fixture);
      time.flushMicrotasks();
      expect(accepted, false);
      expect(time.pendingTimers, isEmpty);
    });
  });

  test(
    'missing optional platform keeps legacy; native errors are not swallowed',
    () async {
      messenger.setMockMethodCallHandler(channel, null);
      expect(
        await NativeReferenceWritingRecognizer().recognize(Uint8List(1)),
        isEmpty,
      );
      messenger.setMockMethodCallHandler(
        channel,
        (_) async => throw PlatformException(code: 'failed'),
      );
      await expectLater(
        NativeReferenceWritingRecognizer().recognize(Uint8List(1)),
        throwsA(isA<PlatformException>()),
      );
    },
  );

  test(
    'actual native vector conversion attaches validated writing geometry',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'reference-writing-test-',
      );
      addTearDown(() => dir.delete(recursive: true));
      messenger.setMockMethodCallHandler(channel, (_) async => fixture);
      final svg = await LocalReferenceVectorizer(supportDirectory: dir).trace(
        await File('test/fixtures/reference_writing/arabic_subtitle.png')
            .readAsBytes(),
      );
      expect(svg, contains(paintWritingAttribute));
      expect(svg, contains('contour-paint-v2'));
    },
    skip: !Platform.isMacOS,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
