import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mbsketch/features/text_editing/data/downloadable_fonts.dart';
import 'package:mbsketch/features/text_editing/presentation/font_download/font_download_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'verified download is cached, reused offline and embedded in project text',
    () async {
      final bytes = (await rootBundle.load('assets/fonts/NotoSansArabic.ttf'))
          .buffer
          .asUint8List();
      final font = DownloadableFont(
        'test',
        'Test Arabic',
        'https://example.com/font.ttf',
        sha256.convert(bytes).toString(),
      );
      Uint8List? stored;
      var requests = 0;
      final repository = DownloadableFonts(
        read: (_) async => stored,
        write: (_, data) async {
          stored = data;
        },
        client: () => MockClient((_) async {
          requests++;
          return http.Response.bytes(bytes, 200);
        }),
      );
      final loaded = await repository.obtain(font);
      final graphic = Graphic(
        text: 'بسم الله',
        font: font.name,
        fontData: base64Encode(loaded),
      );
      final restored = Graphic.fromJson(
        jsonDecode(jsonEncode(graphic.toJson())) as Map<String, dynamic>,
      );
      expect(base64Decode(restored.fontData!), bytes);
      expect(await repository.obtain(font), bytes);
      expect(requests, 1);
    },
  );
  test(
    'damaged font is rejected without caching and retry remains possible',
    () async {
      final font = DownloadableFont(
        'test',
        'Test',
        'https://example.com/font.ttf',
        sha256.convert([1, 2, 3]).toString(),
      );
      var writes = 0;
      final repository = DownloadableFonts(
        read: (_) async => null,
        write: (_, _) async {
          writes++;
        },
        client: () => MockClient((_) async => http.Response('bad data', 200)),
      );
      final cubit = FontDownloadCubit(repository);
      expect(await cubit.obtain(font), isNull);
      expect(cubit.state.error, isNotNull);
      expect(cubit.state.busy, isNull);
      expect(writes, 0);
      expect(await cubit.obtain(font), isNull);
      await cubit.close();
    },
  );
  test('bundled download catalog has unique pinned HTTPS entries', () async {
    final catalog = await DownloadableFonts().catalog();
    expect(catalog.length, 6);
    expect(catalog.map((f) => f.id).toSet().length, 6);
    for (final font in catalog) {
      expect(Uri.parse(font.url).host, 'raw.githubusercontent.com');
      expect(font.url, matches(RegExp(r'/google/fonts/[a-f0-9]{40}/ofl/')));
      expect(font.digest, matches(RegExp(r'^[a-f0-9]{64}$')));
    }
  });
}
