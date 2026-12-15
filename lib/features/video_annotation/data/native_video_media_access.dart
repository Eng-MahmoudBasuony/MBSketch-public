import 'package:flutter/services.dart';

import '../../../core/document/domain/project_json_values.dart' show newId;
import '../domain/contracts/video_media_access.dart';

class NativeVideoMediaAccess implements VideoMediaAccess {
  NativeVideoMediaAccess({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('mbsketch/video-media-access');
  final MethodChannel _channel;
  final String _owner = newId();
  bool _closed = false;
  Future<void>? _closing;
  @override
  Future<VideoFileGrant?> chooseVideo() => _acquire('choose', null);
  @override
  Future<VideoFileGrant> restore(String bookmark) async {
    if (bookmark.isEmpty) throw ArgumentError('Missing media bookmark.');
    final grant = await _acquire('restore', bookmark);
    if (grant == null) {
      throw StateError('Media bookmark could not be restored.');
    }
    return grant;
  }

  Future<VideoFileGrant?> _acquire(String method, String? bookmark) async {
    if (_closed) throw StateError('Media access closed.');
    final response = await _channel.invokeMethod<Object?>(method, {
      'owner': _owner,
      'bookmark': ?bookmark,
    });
    if (response == null) return null;
    if (response is! Map ||
        response['token'] is! String ||
        response['path'] is! String ||
        response['bookmark'] is! String ||
        (response['token'] as String).isEmpty ||
        (response['path'] as String).isEmpty ||
        (response['bookmark'] as String).isEmpty) {
      throw const FormatException('Invalid media grant.');
    }
    final grant = _NativeVideoGrant(
      _channel,
      _owner,
      response['token'] as String,
      response['path'] as String,
      response['bookmark'] as String,
    );
    if (_closed) {
      await grant.close();
      throw StateError('Media access closed during selection.');
    }
    return grant;
  }

  @override
  Future<void> close() {
    _closed = true;
    return _closing ??= _channel.invokeMethod<void>('disposeOwner', {
      'owner': _owner,
    });
  }
}

class _NativeVideoGrant implements VideoFileGrant {
  _NativeVideoGrant(
    this.channel,
    this.owner,
    this.token,
    this.path,
    this.bookmark,
  );
  final MethodChannel channel;
  final String owner, token;
  @override
  final String path;
  @override
  final String bookmark;
  Future<void>? _closing;
  @override
  Future<void> close() => _closing ??= channel.invokeMethod<void>('release', {
    'owner': owner,
    'token': token,
  });
}
