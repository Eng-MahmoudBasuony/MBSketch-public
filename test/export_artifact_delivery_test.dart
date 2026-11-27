import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/export_session/domain/export_artifact.dart';
import 'package:mbsketch/features/export_session/domain/export_delivery_result.dart';
import 'package:mbsketch/infrastructure/desktop_export_file_delivery.dart';
import 'package:mbsketch/infrastructure/export_artifact_io.dart';
import 'package:mbsketch/infrastructure/export_cancellation.dart';
import 'package:mbsketch/infrastructure/file_picker_memory.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _StreamingSource extends Fake implements File {
  _StreamingSource(this.read);
  final Stream<List<int>> Function() read;
  var opens = 0;
  @override
  Stream<List<int>> openRead([int? start, int? end]) {
    opens++;
    return read();
  }

  @override
  Future<Uint8List> readAsBytes() =>
      throw StateError('Whole-file reads are forbidden.');
}

class _NeverMaterialize implements ExportArtifact {
  _NeverMaterialize(this.source);
  final FileExportArtifact source;
  @override
  Uint8List? get bytes => null;
  @override
  String get filePath => source.filePath;
  @override
  Future<Uint8List> readAsBytes() =>
      throw StateError('Native picker must use filePath.');
  @override
  Future<void> dispose() => source.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp(
      'mbsketch-stream-delivery-',
    );
    addTearDown(() => directory.delete(recursive: true));
  });

  test(
    'file delivery streams bounded chunks and replaces only a completed copy',
    () async {
      final target = File('${directory.path}/video.mp4');
      await target.writeAsString('original destination');
      final chunk = Uint8List.fromList(
        List.generate(64 * 1024, (i) => i % 251),
      );
      final source = _StreamingSource(() async* {
        for (var i = 0; i < 128; i++) {
          yield chunk;
        }
      });
      expect(await copyExportFile(source: source, destination: target), isNull);
      expect(source.opens, 1);
      expect(await target.length(), chunk.length * 128);
      final first = await target
          .openRead(0, chunk.length)
          .fold<List<int>>([], (all, part) => all..addAll(part));
      expect(first, chunk);
      expect((await directory.list().toList()).map((entry) => entry.path), [
        target.path,
      ]);
    },
  );

  test('cancelled or failed streams preserve a pre-existing destination and clean staging', () async {
    final target = File('${directory.path}/video.mp4');
    await target.writeAsString('protected original');
    final cancellation = ExportCancellation();
    final cancelled = _StreamingSource(() async* {
      yield [1, 2, 3];
      cancellation.cancel();
      yield [4, 5, 6];
    });
    await expectLater(
      copyExportFile(
        source: cancelled,
        destination: target,
        cancellation: cancellation,
      ),
      throwsA(isA<ExportCancelled>()),
    );
    expect(await target.readAsString(), 'protected original');
    final failure = StateError('source read failed');
    final failed = _StreamingSource(() async* {
      yield [1, 2];
      throw failure;
    });
    await expectLater(
      copyExportFile(source: failed, destination: target),
      throwsA(same(failure)),
    );
    expect(await target.readAsString(), 'protected original');
    expect((await directory.list().toList()).map((entry) => entry.path), [
      target.path,
    ]);
  });

  test('delivery rejects an owned output folder and its symlink aliases before writing', () async {
    final owned = await directory.createTemp('owned-encoder-');
    final source = File('${owned.path}/video.mp4');
    await source.writeAsString('encoded original');
    for (final target in [source, File('${owned.path}/another.mp4')]) {
      await expectLater(
        copyExportFile(
          source: source,
          destination: target,
          ownedSourceDirectory: owned,
        ),
        throwsA(isA<FileSystemException>()),
      );
    }
    if (!Platform.isWindows) {
      final alias = Link('${directory.path}/owned-alias');
      await alias.create(owned.path);
      await expectLater(
        copyExportFile(
          source: source,
          destination: File('${alias.path}/another.mp4'),
          ownedSourceDirectory: owned,
        ),
        throwsA(isA<FileSystemException>()),
      );
      final fileAlias = Link('${directory.path}/video-alias.mp4');
      await fileAlias.create(source.path);
      await expectLater(
        copyExportFile(
          source: source,
          destination: File(fileAlias.path),
          ownedSourceDirectory: owned,
        ),
        throwsA(isA<FileSystemException>()),
      );
    }
    expect(await source.readAsString(), 'encoded original');
    expect((await owned.list().toList()).map((file) => file.path), [
      source.path,
    ]);
  });

  test('file artifact cleanup shares one pending operation and rejects disposed reads', () async {
    final staging = await directory.createTemp('encoded-');
    final source = File('${staging.path}/video.mp4');
    await source.writeAsBytes([1, 2, 3]);
    final artifact = FileExportArtifact(
      path: source.path,
      stagingDirectory: staging,
    );
    final first = artifact.dispose();
    expect(artifact.dispose(), same(first));
    await first;
    expect(await staging.exists(), isFalse);
    await artifact.dispose();
    await expectLater(artifact.readAsBytes(), throwsStateError);
  });

  test(
    'native picker delivers a file without asking its artifact for bytes',
    () async {
      if (!Platform.isMacOS) return;
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = previous);
      final staging = await directory.createTemp('encoded-');
      final source = File('${staging.path}/video.mp4');
      await source.writeAsBytes([1, 2, 3, 4, 5]);
      final destination = File('${directory.path}/saved.mp4');
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'saveExportFile');
        expect((call.arguments as Map).containsKey('bytes'), isFalse);
        expect((call.arguments as Map)['fileName'], 'saved.mp4');
        expect((call.arguments as Map)['sourcePath'], source.path);
        await copyExportFile(source: source, destination: destination);
        return {'path': destination.path};
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      final artifact = _NeverMaterialize(
        FileExportArtifact(path: source.path, stagingDirectory: staging),
      );
      final result = await FilePickerMemory().saveArtifact(
        fileName: 'saved.mp4',
        artifact: artifact,
        mimeType: 'video/mp4',
        format: 'mp4',
      );
      expect(result.kind, ExportDeliveryKind.saved);
      expect(await destination.readAsBytes(), [1, 2, 3, 4, 5]);
      expect(
        await source.exists(),
        isTrue,
        reason: 'Delivery borrows the file; the session owns cleanup.',
      );
      await artifact.dispose();
      expect(await source.exists(), isFalse);
    },
  );
}
