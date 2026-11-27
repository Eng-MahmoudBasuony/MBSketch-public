import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_media_access.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('video-media-test');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));
  test(
    'grants preserve opaque bookmarks and release only their owner once',
    () async {
      final calls = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method == 'choose' || call.method == 'restore') {
          return {
            'path': '/moved/video.mov',
            'token': 'lease',
            'bookmark': 'opaque-renewed',
          };
        }
        return null;
      });
      final access = NativeVideoMediaAccess(channel: channel);
      final grant = (await access.chooseVideo())!;
      expect(grant.path, '/moved/video.mov');
      expect(grant.bookmark, 'opaque-renewed');
      final releasing = grant.close();
      expect(grant.close(), same(releasing));
      await releasing;
      final restored = await access.restore('opaque-old');
      expect((calls.last.arguments as Map)['bookmark'], 'opaque-old');
      expect(restored.bookmark, 'opaque-renewed');
      final closing = access.close();
      expect(access.close(), same(closing));
      await closing;
      expect(calls.where((c) => c.method == 'release').length, 1);
      final owner = (calls.first.arguments as Map)['owner'];
      expect((calls.last.arguments as Map)['owner'], owner);
      await expectLater(access.chooseVideo(), throwsStateError);
    },
  );
  test(
    'closing during picker revokes late grants without transferring ownership',
    () async {
      final response = Completer<Object?>();
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return call.method == 'choose' ? response.future : null;
      });
      final access = NativeVideoMediaAccess(channel: channel);
      final pending = access.chooseVideo();
      final failed = expectLater(pending, throwsStateError);
      await access.close();
      response.complete({
        'path': '/video.mov',
        'token': 'late',
        'bookmark': 'opaque',
      });
      await failed;
      expect(calls, ['choose', 'disposeOwner', 'release']);
    },
  );
}
