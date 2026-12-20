import 'dart:convert';
import 'dart:typed_data';

import '../../design_profiles/domain/contracts/design_reference_decoder.dart';
import '../../design_profiles/domain/design_profile.dart';
import 'drawing_style.dart';

/// One sequential upload per grant. Offsets count decoded bytes. Starting at
/// zero replaces a partial upload without invalidating finished assets.
final class StyleImages {
  final _images = <String, DesignReference>{};
  final _buffer = BytesBuilder();
  bool _busy = false;
  bool _closed = false;
  static const chunkLimit = 44000;

  DesignReference lookup(String id) =>
      _images[id] ?? (throw const EditFailure('UNKNOWN_REFERENCE'));

  void close() {
    _closed = true;
    _images.clear();
    _buffer.clear();
  }

  Future<Map<String, dynamic>> stage(
    DesignReferenceDecoder decoder,
    int offset,
    String chunk,
    bool last,
    bool Function() valid,
  ) async {
    if (_closed || !valid()) throw const EditFailure('UPLOAD_CANCELLED');
    if (_busy) throw const EditFailure('UPLOAD_BUSY');
    if (offset == 0) _buffer.clear();
    if (offset != _buffer.length ||
        chunk.isEmpty ||
        chunk.length > chunkLimit) {
      throw const EditFailure('INVALID_CHUNK');
    }
    _busy = true;
    try {
      final bytes = base64Decode(chunk);
      if (offset + bytes.length > designReferenceByteLimit) {
        throw const EditFailure('IMAGE_TOO_LARGE');
      }
      _buffer.add(bytes);
      if (!last) return {'nextOffset': _buffer.length};
      final image = await decoder.import('Style image', _buffer.takeBytes());
      if (_closed || !valid()) throw const EditFailure('UPLOAD_CANCELLED');
      final total = _images.values.fold<int>(0, (n, r) => n + r.png.length);
      if (!_images.containsKey(image.digest) &&
          (_images.length >= designReferenceLimit ||
              total + image.png.length > designReferenceSetByteLimit)) {
        throw const EditFailure('STYLE_IMAGE_LIMIT');
      }
      _images[image.digest] = image;
      return {'imageId': image.digest};
    } on EditFailure {
      rethrow;
    } catch (_) {
      throw const EditFailure('INVALID_IMAGE');
    } finally {
      _busy = false;
    }
  }
}
