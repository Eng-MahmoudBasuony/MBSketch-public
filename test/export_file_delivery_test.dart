import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/platform/export/export_file_delivery_io.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('mbsketch/export-file');
  final calls = <MethodCall>[];
  Object? reply;
  setUp(() {
    calls.clear();
    reply = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (reply is PlatformException) throw reply!;
          return reply;
        });
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );
  Future<Uri?> save({String name = 'درس / Flutter.mov'}) =>
      saveNativeExportFile(
        sourcePath: '/cache/session/video.mov',
        fileName: name,
        mimeType: 'video/quicktime',
        initialDirectory: 'content://documents/initial',
      );
  test(
    'mobile bridge transfers only source identity and sanitized Unicode name',
    () async {
      reply = 'content://documents/saved';
      expect(await save(), Uri.parse(reply! as String));
      expect(calls.single.method, 'save');
      expect(calls.single.arguments, {
        'sourcePath': '/cache/session/video.mov',
        'fileName': 'درس _ Flutter.mov',
        'mimeType': 'video/quicktime',
        'initialDirectory': 'content://documents/initial',
      });
      reply = 'file:///documents/export.mov';
      expect(await save(), Uri.parse(reply! as String));
    },
  );
  test('native cancellation stays distinct from completed delivery', () async {
    expect(await save(), isNull);
    expect(calls, hasLength(1));
  });
  test(
    'native failure and busy errors propagate without a false success',
    () async {
      for (final code in ['export_delivery_failed', 'export_delivery_busy']) {
        reply = PlatformException(code: code);
        await expectLater(
          save(),
          throwsA(isA<PlatformException>().having((e) => e.code, 'code', code)),
        );
      }
    },
  );
  test('invalid arguments fail before native UI is requested', () async {
    await expectLater(
      saveNativeExportFile(
        sourcePath: '',
        fileName: 'clip.mp4',
        mimeType: 'video/mp4',
      ),
      throwsArgumentError,
    );
    await expectLater(save(name: '..'), throwsArgumentError);
    await expectLater(
      saveNativeExportFile(
        sourcePath: '/cache/video',
        fileName: 'clip.mp4',
        mimeType: 'video/mp4\ninvalid',
      ),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });
  test(
    'an unexpected native URI cannot be reported as a saved artifact',
    () async {
      reply = 'https://example.invalid/video.mov';
      await expectLater(
        save(),
        throwsA(
          isA<PlatformException>().having(
            (e) => e.code,
            'code',
            'invalid_export_destination',
          ),
        ),
      );
    },
  );
}
