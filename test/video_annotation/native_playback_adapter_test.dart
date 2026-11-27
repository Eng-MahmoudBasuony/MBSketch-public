import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_playback.dart';

import 'video_document_test.dart' as fixture;

Map<String, Object> frame(int session) => {
  'kind': 'frame',
  'session': session,
  'serial': 2,
  'presentationUs': 33333,
  'clockUs': 33334,
  'width': 1080,
  'height': 1920,
};
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const methods = MethodChannel('mbsketch/test-video-methods');
  const eventMethods = MethodChannel('mbsketch/test-video-events');
  const events = EventChannel('mbsketch/test-video-events');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  setUp(() {
    messenger.setMockMethodCallHandler(eventMethods, (_) async => null);
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockMethodCallHandler(eventMethods, null);
  });
  test(
    'exact media seek, volume validation and shared close ownership',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(methods, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'prepare':
            return {'textureId': 11, 'session': 3};
          case 'seek':
          case 'pause':
            return frame(3);
          default:
            return null;
        }
      });
      final player = NativeVideoPlayback(methods: methods, events: events);
      expect((await player.prepare(fixture.source())).textureId, 11);
      final displayed = await player.seek(SourceFrameTime(1, 30));
      expect(displayed.presentationTime.inMicroseconds, 33333);
      final args = calls.firstWhere((c) => c.method == 'seek').arguments as Map;
      expect(args['value'], 1);
      expect(args['timescale'], 30);
      await player.play();
      expect((await player.pause())!.clockTime.inMicroseconds, 33334);
      await player.setVolume(.4);
      expect(() => player.setVolume(double.nan), throwsArgumentError);
      final close = player.close();
      expect(player.close(), same(close));
      await close;
      expect(calls.where((c) => c.method == 'dispose'), hasLength(1));
      final dispose = calls.last.arguments as Map;
      expect(dispose['owner'], (calls.first.arguments as Map)['owner']);
      expect(dispose.containsKey('session'), isFalse);
    },
  );
  test('closing during prepare cancels the owned native request before its response', () async {
    final response = Completer<Object?>();
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(methods, (call) async {
      calls.add(call);
      if (call.method == 'prepare') return response.future;
      if (call.method == 'dispose' &&
          (call.arguments as Map).containsKey('session')) {
        throw PlatformException(code: 'stale-session');
      }
      return null;
    });
    final player = NativeVideoPlayback(methods: methods, events: events);
    final prepare = player.prepare(fixture.source());
    final failure = expectLater(prepare, throwsStateError);
    await Future<void>.delayed(Duration.zero);
    await player.close();
    expect(calls.any((c) => c.method == 'dispose'), isTrue);
    response.complete({'textureId': 11, 'session': 3});
    await failure;
  });
  test(
    'source preparation invalidates an outstanding native pause snapshot',
    () async {
      final pause = Completer<Object?>(), replacement = Completer<Object?>();
      var preparations = 0;
      messenger.setMockMethodCallHandler(methods, (call) async {
        if (call.method == 'pause') return pause.future;
        if (call.method == 'prepare') {
          preparations++;
          return preparations == 1
              ? {'textureId': 11, 'session': 3}
              : replacement.future;
        }
        return null;
      });
      final player = NativeVideoPlayback(methods: methods, events: events);
      addTearDown(player.close);
      await player.prepare(fixture.source());
      final pendingPause = player.pause();
      final rejected = expectLater(pendingPause, throwsStateError);
      final preparing = player.prepare(fixture.source(fingerprint: 'new'));
      pause.complete(frame(3));
      await rejected;
      replacement.complete({'textureId': 12, 'session': 4});
      await preparing;
    },
  );
  test('malformed or unknown frame packets never become playback state', () {
    final valid = frame(3);
    expect(decodePresentedVideoFrame(valid).width, 1080);
    for (final changed in [
      {...valid, 'kind': 'unknown'},
      {...valid, 'presentationUs': -1},
      {...valid, 'width': 0},
      {...valid, 'clockUs': 2.5},
    ]) {
      expect(
        () => decodePresentedVideoFrame(changed),
        throwsA(anyOf(isA<FormatException>(), isA<ArgumentError>())),
      );
    }
  });
}
