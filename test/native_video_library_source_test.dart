import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/library/data/built_in_artwork.dart';

class _OriginalBundle extends CachingAssetBundle {
  _OriginalBundle(this.source);
  final String source;
  String? requested;
  @override
  Future<ByteData> load(String key) async {
    requested = key;
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(source)));
  }
}

void main() {
  test('annotation loads original catalog path and exact SVG without reveal rewriting', () async {
    const source =
        '<svg width="10" height="20">\n<!-- ألوان الأصل -->\n<path d="M0 0L2 3" stroke="#ff1234"/>\n</svg>';
    final assets = _OriginalBundle(source);
    final item = <String, dynamic>{
      'asset': 'assets/library/example.svg',
      'name': 'Original',
      'reveal': 'contour-paint',
    };
    final graphic = await readOriginalBuiltInArtwork(item, assets: assets);
    expect(assets.requested, item['asset']);
    expect(graphic.name, 'Original');
    expect(graphic.svg, source);
    expect(graphic.svg, isNot(contains('data-mbsketch-reveal')));
  });
}
