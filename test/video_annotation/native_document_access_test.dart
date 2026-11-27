import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_document_access.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';

import 'video_document_test.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('video-document-test');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('document access requires an owned path and retains exact codec payload and digest', () async {
    final original = VideoDocumentFile(
      fixture.document(),
      original: {'future': 'retained'},
    );
    final codec = VideoDocumentCodec();
    final bytes = Uint8List.fromList(utf8.encode(codec.encode(original)));
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return switch (call.method) {
        'open' ||
        'destination' => {'path': '/selected.mbsketch-video', 'token': 'owned'},
        'read' => {'bytes': bytes, 'fingerprint': 'opened-digest'},
        'write' => 'saved-digest',
        _ => null,
      };
    });
    final access = NativeVideoDocumentAccess(channel: channel);
    await expectLater(access.read('/unowned'), throwsStateError);
    final path = (await access.chooseDocument())!;
    final read = await access.read(path);
    expect(codec.toJson(read.file), codec.toJson(original));
    expect(read.contentFingerprint, 'opened-digest');
    expect(
      await access.save(
        path,
        read.file,
        expectedFingerprint: read.contentFingerprint,
      ),
      'saved-digest',
    );
    final write = calls.singleWhere((call) => call.method == 'write');
    expect((write.arguments as Map)['token'], 'owned');
    expect((write.arguments as Map)['expectedFingerprint'], 'opened-digest');
    expect((write.arguments as Map)['bytes'], bytes);
    final closing = access.close();
    expect(access.close(), same(closing));
    await closing;
    expect(calls.where((call) => call.method == 'disposeOwner').length, 1);
    await expectLater(access.chooseDocument(), throwsStateError);
  });

  test(
    'cancelled picker does not transfer a late path after owner disposal',
    () async {
      final pending = Completer<Object?>();
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'destination' ? pending.future : null,
      );
      final access = NativeVideoDocumentAccess(channel: channel);
      final choosing = access.chooseDestination('video.mbsketch-video');
      final rejected = expectLater(choosing, throwsStateError);
      var closed = false;
      final closing = access.close().then((_) => closed = true);
      await Future<void>.delayed(Duration.zero);
      expect(closed, isFalse);
      pending.complete({'path': '/late.mbsketch-video', 'token': 'late'});
      await rejected;
      await closing;
      expect(closed, isTrue);
    },
  );
}
