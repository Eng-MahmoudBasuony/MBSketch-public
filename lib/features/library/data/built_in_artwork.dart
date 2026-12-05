import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/document/domain/project.dart';
import 'flutter_demo_artwork.dart' show prepareBuiltInArtwork;

Future<List<Map<String, dynamic>>> readBuiltInArtworkCatalog() async =>
    (jsonDecode(
      await rootBundle.loadString('assets/library/catalog.json', cache: false),
    ) as List).cast<Map<String, dynamic>>();

Future<Graphic> readBuiltInArtwork(Map<String, dynamic> item) async {
  final source = await rootBundle.loadString(item['asset']);
  return Graphic(name: item['name'], svg: prepareBuiltInArtwork(source, item));
}

/// Annotation inserts the original SVG, without editor-specific reveal metadata.
Future<Graphic> readOriginalBuiltInArtwork(
  Map<String, dynamic> item, {
  AssetBundle? assets,
}) async => Graphic(
  name: item['name'] as String,
  svg: await (assets ?? rootBundle).loadString(item['asset'] as String),
);
