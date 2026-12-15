import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class DownloadableFont {
  const DownloadableFont(this.id, this.name, this.url, this.digest);
  final String id, name, url, digest;
  bool valid(Uint8List bytes) =>
      bytes.length <= 8 * 1024 * 1024 &&
      sha256.convert(bytes).toString() == digest;
}

abstract interface class FontDownloadRepository {
  Future<List<DownloadableFont>> catalog();
  Future<Uint8List?> cached(DownloadableFont font);
  Future<Uint8List> obtain(DownloadableFont font);
}
