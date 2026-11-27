import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as paths;

import '../../../infrastructure/export_cancellation.dart';
import '../domain/video_source.dart';
import 'video_document_codec.dart';

/// A folder keeps already-compressed video streamable instead of loading or
/// recompressing it into a giant in-memory ZIP. Embedded ink/audio/hand payloads
/// retain the existing codecs. Only a complete verified folder is published.
class VideoPortableStore {
  static const documentName = 'project.mbsketch-video';
  static const mediaDirectory = 'media';

  /// Edited portable documents keep a relative source reference when saved.
  /// Refuse an externally rebound source instead of silently making a package
  /// depend on another directory. Path resolution runs outside the UI isolate.
  Future<VideoDocumentFile> relativeFile(
    String directory,
    VideoDocumentFile file,
  ) => Isolate.run(() async {
    final root = await Directory(directory).resolveSymbolicLinks();
    final source = await File(file.document.source.path).resolveSymbolicLinks();
    if (!paths.isWithin(root, source)) {
      throw const FormatException('Source is outside the portable package.');
    }
    return file.withDocument(
      file.document.copyWith(
        source: _relocated(
          file.document.source,
          paths.relative(source, from: root),
        ),
      ),
    );
  });

  Future<void> save(
    String destination,
    VideoDocumentFile file, {
    ExportCancellation? cancellation,
    void Function(int copiedBytes, int totalBytes)? onProgress,
    Future<void> Function(String staged, String destination)? publish,
  }) async {
    cancellation?.check();
    final output = Directory(destination);
    if (await FileSystemEntity.type(destination, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError('Portable destination already exists.');
    }
    final temporary = await output.parent.createTemp(
      '.mbsketch-video-package-',
    );
    final events = ReceivePort();
    final prepared = Completer<Object?>(), exited = Completer<void>();
    Isolate? worker;
    SendPort? control;
    Timer? killDeadline;
    var cancelled = false;
    void cancelWorker() {
      cancelled = true;
      control?.send('cancel');
      killDeadline ??= Timer(const Duration(seconds: 2), () {
        if (!exited.isCompleted) worker?.kill(priority: Isolate.immediate);
      });
    }

    final removeCancellation = cancellation?.listen(cancelWorker);
    final subscription = events.listen((message) {
      if (message == null) {
        if (!prepared.isCompleted) {
          prepared.complete(
            cancelled
                ? ExportCancelled()
                : StateError('Portable worker exited without a result.'),
          );
        }
        if (!exited.isCompleted) exited.complete();
      } else if (message is SendPort) {
        control = message;
        if (cancelled) control!.send('cancel');
      } else if (message is Map) {
        switch (message['kind']) {
          case 'progress':
            try {
              onProgress?.call(
                message['copied'] as int,
                message['total'] as int,
              );
            } catch (error) {
              if (!prepared.isCompleted) prepared.complete(error);
              cancelWorker();
            }
          case 'ready':
            if (!prepared.isCompleted) prepared.complete(null);
          case 'error':
            if (!prepared.isCompleted) {
              prepared.complete(
                cancelled
                    ? ExportCancelled()
                    : StateError(message['message'] as String),
              );
            }
        }
      }
    });
    try {
      cancellation?.check();
      worker = await Isolate.spawn(_preparePortable, (
        events.sendPort,
        temporary.path,
        file,
      ), onExit: events.sendPort);
      final error = await prepared.future;
      if (error != null) throw error;
      await exited.future;
      cancellation?.check();
      // Recheck after preparation. Rename is the atomic commit boundary;
      // cancellation applies until this boundary, never removes a committed copy.
      if (await FileSystemEntity.type(destination, followLinks: false) !=
          FileSystemEntityType.notFound) {
        throw StateError('Portable destination appeared during preparation.');
      }
      cancellation?.check();
      if (publish == null) {
        await temporary.rename(destination);
      } else {
        await publish(temporary.path, destination);
      }
    } finally {
      removeCancellation?.call();
      killDeadline?.cancel();
      if (worker != null && !exited.isCompleted) {
        worker.kill(priority: Isolate.immediate);
        await exited.future;
      }
      await subscription.cancel();
      events.close();
      if (await temporary.exists()) await temporary.delete(recursive: true);
    }
  }

  Future<VideoDocumentFile> open(
    String directory, {
    VideoDocumentFile? capturedFile,
  }) => Isolate.run(() async {
    final root = await Directory(directory).resolveSymbolicLinks();
    final file =
        capturedFile ??
        VideoDocumentCodec().decode(
          await File(paths.join(root, documentName)).readAsString(),
        );
    final reference = file.document.source.path;
    if (paths.isAbsolute(reference)) {
      throw const FormatException('Portable video reference must be relative.');
    }
    final resolved = await File(paths.join(root, reference))
        .resolveSymbolicLinks();
    if (!paths.isWithin(root, resolved)) {
      throw const FormatException('Portable video escaped its package.');
    }
    if ((await sha256.bind(File(resolved).openRead()).first).toString() !=
        file.document.source.fingerprint) {
      throw const FormatException('Portable video fingerprint mismatch.');
    }
    return file.withDocument(
      file.document.copyWith(
        source: _relocated(file.document.source, resolved),
      ),
    );
  });
}

VideoSource _relocated(VideoSource source, String path) => VideoSource(
  path: path,
  fingerprint: source.fingerprint,
  width: source.width,
  height: source.height,
  duration: source.duration,
  frameTimes: source.frameTimes,
  frameTicks: source.frameTicks,
  firstPresentationTime: source.firstPresentationTime,
  hasAudio: source.hasAudio,
);

class _DigestSink implements Sink<Digest> {
  Digest? value;
  @override
  void add(Digest data) {
    value = data;
  }

  @override
  void close() {}
}

Future<void> _preparePortable(
  (SendPort, String, VideoDocumentFile) request,
) async {
  final (events, directory, file) = request;
  final control = ReceivePort();
  var cancelled = false;
  control.listen((_) => cancelled = true);
  events.send(control.sendPort);
  void check() {
    if (cancelled) throw ExportCancelled();
  }

  RandomAccessFile? sink;
  try {
    final source = File(file.document.source.path);
    final before = await source.stat();
    if (before.type != FileSystemEntityType.file) {
      throw StateError('Missing portable video source.');
    }
    final extension = paths.extension(source.path);
    final reference = paths.join(
      VideoPortableStore.mediaDirectory,
      'video$extension',
    );
    final media = File(paths.join(directory, reference));
    await media.parent.create();
    sink = await media.open(mode: FileMode.write);
    final digest = _DigestSink(), watch = Stopwatch()..start();
    final hash = sha256.startChunkedConversion(digest);
    var copied = 0;
    await for (final chunk in source.openRead()) {
      check();
      hash.add(chunk);
      await sink.writeFrom(chunk);
      copied += chunk.length;
      if (watch.elapsedMilliseconds >= 100) {
        events.send({
          'kind': 'progress',
          'copied': copied,
          'total': before.size,
        });
        watch.reset();
      }
    }
    hash.close();
    await sink.flush();
    await sink.close();
    sink = null;
    check();
    final after = await source.stat();
    if (before.size != after.size ||
        before.modified != after.modified ||
        digest.value.toString() != file.document.source.fingerprint) {
      throw StateError('Video changed or fingerprint does not match.');
    }
    final portable = file.withDocument(
      file.document.copyWith(
        source: _relocated(file.document.source, reference),
      ),
    );
    await File(paths.join(directory, VideoPortableStore.documentName))
        .writeAsString(VideoDocumentCodec().encode(portable), flush: true);
    check();
    events.send({'kind': 'progress', 'copied': copied, 'total': before.size});
    events.send({'kind': 'ready'});
  } catch (error) {
    events.send({'kind': 'error', 'message': '$error'});
  } finally {
    await sink?.close();
    control.close();
  }
}
