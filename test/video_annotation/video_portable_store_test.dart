import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/features/video_annotation/domain/video_source.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_document_codec.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_portable_store.dart';

import 'video_ink_plan_test.dart' as fixture;

Future<VideoDocumentFile> document(
  Directory root, {
  int length = 200000,
}) async {
  final bytes = List.generate(length, (i) => i % 251);
  final source = File('${root.path}/original.mov');
  await source.writeAsBytes(bytes);
  final old = fixture.fixture().source;
  return VideoDocumentFile(
    fixture.fixture().copyWith(
      source: VideoSource(
        path: source.path,
        fingerprint: sha256.convert(bytes).toString(),
        width: old.width,
        height: old.height,
        duration: old.duration,
        frameTimes: old.frameTimes,
        frameTicks: old.frameTicks,
      ),
    ),
    original: {
      'extension': {'owner': 'preserved'},
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'portable folder retains media and envelope through moving and reopening',
    () async {
      final root = await Directory.systemTemp.createTemp(
        'video-portable-test-',
      );
      addTearDown(() => root.delete(recursive: true));
      final file = await document(root), store = VideoPortableStore();
      final before = await File(file.document.source.path).readAsBytes();
      final saved = '${root.path}/portable', moved = '${root.path}/moved';
      await store.save(saved, file);
      await Directory(saved).rename(moved);
      final opened = await store.open(moved);
      expect(await File(opened.document.source.path).readAsBytes(), before);
      expect(opened.document.id, file.document.id);
      expect(opened.original['extension'], file.original['extension']);
      expect(
        opened.document.annotations.single.id,
        file.document.annotations.single.id,
      );
      expect(await File(file.document.source.path).readAsBytes(), before);
      expect(
        await Directory(root.path)
            .list()
            .any((f) => f.path.contains('.mbsketch-video-package-')),
        isFalse,
      );
    },
  );
  test('different media, prior destination and escaping references fail without destroying originals', () async {
    final root = await Directory.systemTemp.createTemp(
      'video-portable-failure-',
    );
    addTearDown(() => root.delete(recursive: true));
    final file = await document(root), store = VideoPortableStore();
    final output = '${root.path}/portable';
    await store.save(output, file);
    await expectLater(store.save(output, file), throwsStateError);
    final media = File('$output/media/video.mov');
    await media.writeAsBytes([1, 2, 3]);
    await expectLater(store.open(output), throwsFormatException);
    final codec = VideoDocumentCodec();
    final data = codec.toJson(file);
    (data['source'] as Map)['path'] = '../original.mov';
    await File('$output/${VideoPortableStore.documentName}')
        .writeAsString(codec.encode(codec.fromJson(data)));
    await expectLater(store.open(output), throwsFormatException);
    expect(await File(file.document.source.path).length(), 200000);
  });
  test('pre-cancel and progress cancellation leave no published copy or private partial directory', () async {
    final root = await Directory.systemTemp.createTemp(
      'video-portable-cancel-',
    );
    addTearDown(() => root.delete(recursive: true));
    final file = await document(root, length: 8000000),
        store = VideoPortableStore();
    final before = ExportCancellation()..cancel();
    await expectLater(
      store.save('${root.path}/before', file, cancellation: before),
      throwsA(isA<ExportCancelled>()),
    );
    final during = ExportCancellation();
    await expectLater(
      store.save(
        '${root.path}/during',
        file,
        cancellation: during,
        onProgress: (_, _) => during.cancel(),
      ),
      throwsA(isA<ExportCancelled>()),
    );
    expect(await Directory('${root.path}/during').exists(), isFalse);
    expect(
      await Directory(root.path)
          .list()
          .any((f) => f.path.contains('.mbsketch-video-package-')),
      isFalse,
    );
    expect(await File(file.document.source.path).length(), 8000000);
  });
}
