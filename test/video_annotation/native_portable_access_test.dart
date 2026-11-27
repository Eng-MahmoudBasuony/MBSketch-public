import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_document_access.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_portable_store.dart';

import 'video_portable_store_test.dart' as fixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('video-portable-access-test');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('selected parent scopes a streamed copy; moved opening refreshes bookmark and saves relative source', () async {
    final root = await Directory.systemTemp.createTemp(
      'video-package-native-test-',
    );
    addTearDown(() => root.delete(recursive: true));
    final source = await fixture.document(root, length: 1000);
    var selected = root.path;
    final calls = <MethodCall>[];
    Uint8List? saved;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      switch (call.method) {
        case 'packageDirectory':
          return {'path': root.path, 'token': 'parent', 'directory': true};
        case 'open':
          return {'path': selected, 'token': 'package', 'directory': true};
        case 'childGrant':
          return {
            'path': '$selected/${VideoPortableStore.documentName}',
            'token': 'child',
          };
        case 'read':
          return {
            'bytes': Uint8List.fromList(
              await File('$selected/${VideoPortableStore.documentName}')
                  .readAsBytes(),
            ),
            'fingerprint': 'opened',
          };
        case 'packageSourceBookmark':
          return 'fresh-portable-source';
        case 'publishPackage':
          final args = call.arguments as Map;
          await Directory(args['staging'] as String)
              .rename(args['destination'] as String);
          return null;
        case 'write':
          saved = (call.arguments as Map)['bytes'] as Uint8List;
          return 'saved';
        default:
          return null;
      }
    });
    final access = NativeVideoDocumentAccess(channel: channel);
    final copy = await access.savePortableCopy(
      source,
      'Hosted',
      cancellation: ExportCancellation(),
      onProgress: (_, _) {},
    );
    expect(copy, '${root.path}/Hosted.mbsketch-video-package');
    selected = '${root.path}/relocated.mbsketch-video-package';
    await Directory(copy!).rename(selected);
    await File(source.document.source.path).delete();
    final path = (await access.chooseDocument())!;
    final opened = await access.read(path);
    expect(
      opened.file.document.source.path,
      await File('$selected/media/video.mov').resolveSymbolicLinks(),
    );
    expect(
      (opened.file.original['source'] as Map)['bookmark'],
      'fresh-portable-source',
    );
    expect(opened.file.original['extension'], source.original['extension']);
    await access.save(
      path,
      opened.file.withDocument(opened.file.document.copyWith(title: 'edited')),
      expectedFingerprint: opened.contentFingerprint,
    );
    final decoded = VideoDocumentCodec().decode(utf8.decode(saved!));
    expect(decoded.document.source.path, 'media/video.mov');
    expect(decoded.document.title, 'edited');
    expect(
      (calls.singleWhere((c) => c.method == 'write').arguments
          as Map)['expectedFingerprint'],
      'opened',
    );
    await access.close();
    expect(calls.where((c) => c.method == 'disposeOwner').length, 1);
  });
  test(
    'cancelled folder picker creates no package and releases the owner',
    () async {
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return null;
      });
      final root = await Directory.systemTemp.createTemp(
        'video-package-cancel-',
      );
      addTearDown(() => root.delete(recursive: true));
      final source = await fixture.document(root, length: 1000);
      final access = NativeVideoDocumentAccess(channel: channel);
      expect(
        await access.savePortableCopy(
          source,
          'Hosted',
          cancellation: ExportCancellation(),
          onProgress: (_, _) {},
        ),
        isNull,
      );
      expect(await root.list().length, 1);
      await access.close();
      expect(calls, contains('cancelPanel'));
      expect(calls, contains('disposeOwner'));
    },
  );
}
