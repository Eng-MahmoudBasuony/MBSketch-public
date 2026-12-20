import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../../domain/editor_edits.dart';
import '../../../domain/storyboard_reference.dart';
import '../../../domain/style_images.dart';
import '../../../domain/video_style.dart';

/// Bound embedded project size to one placement of each supplied reference.
Future<List> resolveReferences(List scenes, {StyleImages? images}) async {
  final seen = <String>{};
  final result = [];
  for (final scene in scenes) {
    if (scene is! Map || scene['layers'] is! List) {
      throw const EditFailure('INVALID_STORYBOARD');
    }
    final layers = [];
    for (final layer in scene['layers'] as List) {
      if (layer is! Map || !StoryboardReference.kinds.contains(layer['kind'])) {
        layers.add(layer);
        continue;
      }
      final id = layer['value'];
      if (id is! String) throw const EditFailure('UNKNOWN_REFERENCE');
      if (!seen.add(id)) throw const EditFailure('DUPLICATE_REFERENCE');
      if (images != null && id.length == 64) {
        final image = images.lookup(id);
        layers.add({
          ...layer,
          'value': StoryboardReference(image.name, base64Encode(image.png)),
        });
        continue;
      }
      final style = VideoStyle.resolve(id);
      if (style == null || !style.isReference) {
        throw const EditFailure('UNKNOWN_REFERENCE');
      }

      final data = await rootBundle.load(style.asset);
      final png = base64Encode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      layers.add({
        ...layer,
        'value': StoryboardReference('FTP · ${style.title}', png),
      });
    }
    result.add({...scene, 'layers': layers});
  }
  return result;
}
