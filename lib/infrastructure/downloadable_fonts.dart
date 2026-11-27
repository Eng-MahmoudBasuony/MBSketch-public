import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'downloaded_font_cache.dart';

class DownloadableFont {
  const DownloadableFont(this.id, this.name, this.url, this.digest);
  final String id, name, url, digest;
  bool valid(Uint8List bytes) =>
      bytes.length <= 8 * 1024 * 1024 &&
      sha256.convert(bytes).toString() == digest;
}

class DownloadableFonts {
  DownloadableFonts({
    this.read = readDownloadedFont,
    this.write = writeDownloadedFont,
    http.Client Function()? client,
  }) : client = client ?? http.Client.new;
  final Future<Uint8List?> Function(String) read;
  final Future<void> Function(String, Uint8List) write;
  final http.Client Function() client;
  Future<List<DownloadableFont>> catalog() async =>
      (jsonDecode(
            await rootBundle.loadString('assets/fonts/download-catalog.json'),
          ) as List)
          .map(
            (e) => DownloadableFont(
              e['id'] as String,
              e['name'] as String,
              e['url'] as String,
              e['sha256'] as String,
            ),
          )
          .toList();
  Future<Uint8List?> cached(DownloadableFont font) async {
    final bytes = await read(font.id);
    return bytes != null && font.valid(bytes) ? bytes : null;
  }

  Future<Uint8List> obtain(DownloadableFont font) async {
    final saved = await cached(font);
    if (saved != null) return saved;
    final connection = client();
    try {
      final bytes = await (() async {
        final response = await connection.send(
          http.Request('GET', Uri.parse(font.url)),
        );
        if (response.statusCode != 200) {
          throw const FormatException('Font download failed');
        }
        final data = BytesBuilder(copy: false);
        await for (final chunk in response.stream) {
          if (data.length + chunk.length > 8 * 1024 * 1024) {
            throw const FormatException('Font too large');
          }
          data.add(chunk);
        }
        return data.takeBytes();
      })().timeout(const Duration(seconds: 30));
      if (!font.valid(bytes)) {
        throw const FormatException('Font verification failed');
      }
      await write(font.id, bytes);
      return bytes;
    } finally {
      connection.close();
    }
  }
}
