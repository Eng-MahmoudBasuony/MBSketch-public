import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as paths;

import '../../../core/document/domain/project_json_values.dart' show newId;
import '../../../core/media/export_cancellation.dart';
import '../domain/contracts/video_document_access.dart';
import '../domain/contracts/video_document_persistence.dart';
import '../domain/contracts/video_portable_copy_access.dart';
import '../domain/video_package_name.dart';
import 'video_document_codec.dart';
import 'video_portable_store.dart';

/// Native file coordination performs atomic writes under the user's file grant;
/// Dart never assumes that a Save panel grants its entire parent directory.
class NativeVideoDocumentAccess
    implements VideoDocumentAccess, VideoPortableCopyAccess {
  NativeVideoDocumentAccess({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('mbsketch/video-document-access');
  final MethodChannel _channel;
  final String _owner = newId();
  final Map<String, String> _tokens = {};
  final Map<String, String> _packageRoots = {};
  final Set<Future<Object?>> _pending = {};
  final Set<Future<Object?>> _preparations = {};
  bool _closed = false;
  Future<void>? _closing;
  Future<String?>? _portableWork;
  ExportCancellation? _portableCancellation;

  @override
  Future<String?> chooseDocument() => _choose('open', null);
  @override
  Future<String?> chooseDestination(String suggestedName) {
    if (suggestedName.trim().isEmpty) throw ArgumentError('Empty filename.');
    return _choose('destination', suggestedName);
  }

  Future<String?> _choose(String method, String? name) async {
    final result = await _invoke(method, {'name': ?name});
    if (result == null) return null;
    if (result is! Map ||
        result['path'] is! String ||
        result['token'] is! String ||
        (result['path'] as String).isEmpty ||
        (result['token'] as String).isEmpty) {
      throw const FormatException('Invalid document file grant.');
    }
    if (_closed) throw StateError('Document access closed during selection.');
    var path = result['path'] as String;
    if (method == 'open' && result['directory'] == true) {
      final root = path;
      final child = await _invoke('childGrant', {
        'token': result['token'],
        'relativePath': VideoPortableStore.documentName,
      });
      if (child is! Map ||
          child['token'] is! String ||
          child['path'] is! String ||
          (child['token'] as String).isEmpty ||
          (child['path'] as String).isEmpty) {
        throw const FormatException('Invalid package document grant.');
      }
      if (_closed) {
        throw StateError('Document access closed during package selection.');
      }
      path = child['path'] as String;
      _packageRoots[path] = root;
      _tokens[path] = child['token'] as String;
      return path;
    }
    _tokens[path] = result['token'] as String;
    return path;
  }

  @override
  Future<SavedVideoDocument> read(String path) => _prepare(() => _read(path));

  Future<SavedVideoDocument> _read(String path) async {
    final result = await _invoke('read', {'token': _token(path)});
    if (result is! Map ||
        result['bytes'] is! Uint8List ||
        result['fingerprint'] is! String ||
        (result['fingerprint'] as String).isEmpty) {
      throw const FormatException('Invalid saved document.');
    }
    final bytes = result['bytes'] as Uint8List;
    final file = await Isolate.run(
      () => VideoDocumentCodec().decode(utf8.decode(bytes)),
    );
    if (_closed) throw StateError('Document access closed during read.');
    final root = _packageRoots[path];
    if (root == null) {
      return SavedVideoDocument(file, result['fingerprint'] as String);
    }
    // Verify/rebase the actual packaged source, then mint a fresh child bookmark.
    // A retained bookmark from another machine must never select its old video.
    final rebased = await VideoPortableStore().open(root, capturedFile: file);
    final bookmark = await _invoke('packageSourceBookmark', {
      'token': _token(path),
      'path': rebased.document.source.path,
    });
    if (bookmark is! String || bookmark.isEmpty) {
      throw const FormatException('Invalid packaged source bookmark.');
    }
    return SavedVideoDocument(
      VideoDocumentFile(
        rebased.document,
        original: {
          ...rebased.original,
          'source': {
            if (rebased.original['source'] case final Map previous) ...previous,
            'bookmark': bookmark,
          },
        },
      ),
      result['fingerprint'] as String,
    );
  }

  @override
  Future<String> save(
    String path,
    VideoDocumentFile file, {
    String? expectedFingerprint,
  }) => _prepare(() => _save(path, file, expectedFingerprint));

  Future<String> _save(
    String path,
    VideoDocumentFile file,
    String? expectedFingerprint,
  ) async {
    final token = _token(path);
    final root = _packageRoots[path];
    final encodedFile = root == null
        ? file
        : await VideoPortableStore().relativeFile(root, file);
    final bytes = await Isolate.run(
      () => Uint8List.fromList(
        utf8.encode(VideoDocumentCodec().encode(encodedFile)),
      ),
    );
    final result = await _invoke('write', {
      'token': token,
      'bytes': bytes,
      'expectedFingerprint': ?expectedFingerprint,
    });
    if (result is! String || result.isEmpty) {
      throw const FormatException('Invalid saved fingerprint.');
    }
    return result;
  }

  String _token(String path) =>
      _tokens[path] ??
      (throw StateError('Document path has no owned file grant.'));

  @override
  Future<String?> savePortableCopy(
    VideoDocumentFile snapshot,
    String folderName, {
    required ExportCancellation cancellation,
    required void Function(int copied, int total) onProgress,
  }) {
    if (_closed || _portableWork != null) {
      throw StateError('Portable copy unavailable.');
    }
    if (!VideoPackageName.valid(folderName)) {
      throw ArgumentError('Invalid package name.');
    }
    _portableCancellation = cancellation;
    final work = Future<String?>(
      () => _copyPackage(snapshot, folderName, cancellation, onProgress),
    );
    _portableWork = work;
    return work.whenComplete(() {
      _portableWork = null;
      _portableCancellation = null;
    });
  }

  Future<String?> _copyPackage(
    VideoDocumentFile snapshot,
    String name,
    ExportCancellation cancellation,
    void Function(int, int) progress,
  ) async {
    final stopListening = cancellation.listen(() {
      unawaited(
        _channel
            .invokeMethod<void>('cancelPanel', {'owner': _owner})
            .then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      );
    });
    try {
      cancellation.check();
      final root = await _choose('packageDirectory', null);
      cancellation.check();
      if (root == null) return null;
      final destination = paths.join(
        root,
        '$name${VideoPackageName.extension}',
      );
      await VideoPortableStore().save(
        destination,
        snapshot,
        cancellation: cancellation,
        onProgress: progress,
        publish: (staged, output) async {
          await _invoke('publishPackage', {
            'token': _token(root),
            'staging': staged,
            'destination': output,
          });
        },
      );
      return destination;
    } finally {
      stopListening();
    }
  }

  Future<Object?> _invoke(String method, Map<String, Object?> arguments) {
    if (_closed) throw StateError('Document access closed.');
    final operation = _channel.invokeMethod<Object?>(method, {
      'owner': _owner,
      ...arguments,
    });
    _pending.add(operation);
    return operation.whenComplete(() => _pending.remove(operation));
  }

  Future<T> _prepare<T>(Future<T> Function() prepare) {
    if (_closed) return Future<T>.error(StateError('Document access closed.'));
    final work = Future<T>(prepare);
    _preparations.add(work);
    return work.whenComplete(() => _preparations.remove(work));
  }

  @override
  Future<void> close() {
    _closed = true;
    _portableCancellation?.cancel();
    return _closing ??= _dispose();
  }

  Future<void> _dispose() async {
    // Native disposal cancels its panel, waits for coordinated I/O, then releases
    // all this owner's leases. Independent workspace/media owners stay live.
    final copy = _portableWork;
    await _channel.invokeMethod<void>('cancelPanel', {'owner': _owner});
    if (copy != null) {
      // Streamed workers share the process directory grant. Release it only
      // after their cancellation/atomic-publication boundary has settled.
      await copy.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    }
    await Future.wait(
      _preparations.toList().map(
        (work) => work.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      ),
    );
    await _channel.invokeMethod<void>('disposeOwner', {'owner': _owner});
    await Future.wait(
      _pending.map(
        (job) => job.then<void>((_) {}, onError: (Object _, StackTrace _) {}),
      ),
    );
    _tokens.clear();
    _packageRoots.clear();
  }
}
