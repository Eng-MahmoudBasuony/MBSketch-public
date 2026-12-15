import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/document/domain/project_json_values.dart' show newId;
import '../../../core/media/export_cancellation.dart';
import '../domain/export/video_export_work.dart';
import '../domain/contracts/video_mp4_encoder.dart';

/// Each publication owns one selected-file grant. No MP4 bytes cross the method
/// channel; native coordinated I/O streams and atomically commits the file.
class NativeVideoExportPublisher implements VideoExportPublisher {
  NativeVideoExportPublisher({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('mbsketch/video-export-files');
  final MethodChannel _channel;
  final _operations = <_Publication>{};
  Future<void>? _closing;

  @override
  VideoExportPublication publish(EncodedVideo video, String suggestedName) {
    if (_closing != null) throw StateError('Video export publisher closed.');
    if (video.path.isEmpty || suggestedName.trim().isEmpty) {
      throw ArgumentError('Invalid video publication input.');
    }
    final operation = _Publication(_channel, video.path, suggestedName);
    _operations.add(operation);
    operation.result
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() => _operations.remove(operation));
    return operation;
  }

  Future<void> close() => _closing ??= _dispose();
  Future<void> _dispose() async {
    final pending = _operations.toList();
    for (final operation in pending) {
      operation.cancel();
    }
    await Future.wait(
      pending.map(
        (operation) => operation.result.then<void>(
          (_) {},
          onError: (Object _, StackTrace _) {},
        ),
      ),
    );
  }
}

class _Publication implements VideoExportPublication {
  _Publication(this.channel, this.sourcePath, this.name) {
    result = _run();
  }
  final MethodChannel channel;
  final String sourcePath, name;
  final String owner = newId();
  bool _cancelled = false;
  bool _finished = false;
  Object? _cancelError;
  Future<void>? _cancellation;
  @override
  late final Future<String?> result;

  @override
  void cancel() {
    if (_cancelled || _finished) return;
    _cancelled = true;
    _cancellation = channel
        .invokeMethod<void>('cancel', {'owner': owner})
        .then<void>(
          (_) {},
          onError: (Object error, StackTrace _) {
            _cancelError = error;
          },
        );
  }

  Future<String?> _run() async {
    String? committedPath;
    try {
      final grant = await channel.invokeMethod<Object?>('destination', {
        'owner': owner,
        'name': name,
      });
      if (grant == null) return null;
      if (_cancelError != null) throw _cancelError!;
      if (_cancelled) throw ExportCancelled();
      if (grant is! Map ||
          grant['token'] is! String ||
          grant['path'] is! String ||
          (grant['token'] as String).isEmpty ||
          (grant['path'] as String).isEmpty) {
        throw const FormatException('Invalid video destination grant.');
      }
      final published = await channel.invokeMethod<Object?>('copy', {
        'owner': owner,
        'token': grant['token'],
        'sourcePath': sourcePath,
      });
      if (published is! Map ||
          published['path'] != grant['path'] ||
          published['bytes'] is! int ||
          (published['bytes'] as int) <= 0 ||
          published['sha256'] is! String ||
          !RegExp(r'^[0-9a-f]{64}$').hasMatch(published['sha256'] as String)) {
        throw const FormatException('Invalid published video receipt.');
      }
      committedPath = published['path'] as String;
      return committedPath;
    } on PlatformException catch (error) {
      if (error.code == 'export-cancelled') throw ExportCancelled();
      rethrow;
    } finally {
      // Native disposal waits for its panel/hash/copy before revoking the grant.
      // The controller still owns the encoded source throughout this future.
      _finished = true;
      await _cancellation;
      try {
        await channel.invokeMethod<void>('disposeOwner', {'owner': owner});
      } catch (error) {
        throw VideoExportPublicationFailure(
          error,
          committedPath: committedPath,
        );
      }
    }
  }
}
