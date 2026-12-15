import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../domain/startup_artwork.dart';
import '../domain/startup_assets.dart';

/// Owns precisely the five opening artwork images. No global image cache,
/// project artwork store or document resource shares ownership of these handles.
class StartupArtworkAssets implements StartupArtworkOwner {
  StartupArtworkAssets({Future<ui.Image> Function(String asset)? decodeAsset})
    : _decodeAsset = decodeAsset ?? _decode;

  static const paperAsset = StartupAssets.paper;
  static const logoAsset = StartupAssets.logo;
  static const strokeAsset = StartupAssets.stroke;
  static const pencilAsset = StartupAssets.pencil;
  static const captionAsset = StartupAssets.caption;
  static const _assets = [
    paperAsset,
    logoAsset,
    strokeAsset,
    pencilAsset,
    captionAsset,
  ];

  final Future<ui.Image> Function(String) _decodeAsset;
  final _images = <String, ui.Image>{};
  final _failures = <String, Object>{};
  Future<void>? _pending;
  bool _disposed = false;

  @override
  ui.Image? get paper => _images[paperAsset];
  @override
  ui.Image? get logo => _images[logoAsset];
  @override
  ui.Image? get stroke => _images[strokeAsset];
  @override
  ui.Image? get pencil => _images[pencilAsset];
  @override
  ui.Image? get caption => _images[captionAsset];
  @override
  bool get isReady => !_disposed && _images.length == _assets.length;
  @override
  bool get isDisposed => _disposed;
  @override
  Object? get error => _failures.values.firstOrNull;

  static Future<ui.Image> _decode(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  /// Failed attempts are retained until explicit Retry. Concurrent callers
  /// borrow the same bounded load, and no successful image is decoded twice.
  @override
  Future<void> load() {
    if (_disposed) return Future.value();
    return _pending ??= _loadMissing();
  }

  Future<void> _loadMissing() async {
    // Five bounded independent decodes; unlike a project cache, growth is fixed.
    await Future.wait(
      _assets.map((asset) async {
        if (_disposed ||
            _images.containsKey(asset) ||
            _failures.containsKey(asset)) {
          return;
        }
        try {
          final image = await _decodeAsset(asset);
          if (_disposed) {
            image.dispose();
          } else {
            _images[asset] = image;
          }
        } catch (error) {
          if (!_disposed) _failures[asset] = error;
        }
      }),
    );
  }

  @override
  Future<void> retryFailed() async {
    await _pending;
    if (_disposed || _failures.isEmpty) return;
    _failures.clear();
    _pending = null;
    await load();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      await _pending;
      return;
    }
    _disposed = true;
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    _failures.clear();
    await _pending;
  }
}
