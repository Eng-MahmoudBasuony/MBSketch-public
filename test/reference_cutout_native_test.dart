import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';

import 'reference_studio_test.dart' as helpers;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'an entirely duplicated cutout can become an empty renderable SVG',
    () async {
      if (!Platform.isMacOS) return;
      final temp = await Directory.systemTemp.createTemp('cutout-empty-native');
      addTearDown(() => temp.delete(recursive: true));
      final svg = await LocalReferenceVectorizer(supportDirectory: temp)
          .trace(await helpers.png(const Color(0x00000000)));
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final artwork = await store.load(Graphic(svg: svg));
      expect(artwork.isRaster, false);
      expect(artwork.paths, isEmpty);
    },
  );
}
