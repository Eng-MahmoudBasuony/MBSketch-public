import 'dart:convert';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/raster_artwork.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/graphic_file_export.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ArtworkStore store;
  setUp(() => store = ArtworkStore());
  tearDown(() => store.dispose());
  const svg =
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 20 10"><path d="M0 0H20V10H0Z" fill="red"/></svg>';
  test(
    'SVG saves exact original source, independent of scene transforms',
    () async {
      final g = Graphic(name: 'عنوان.svg', svg: svg, x: 200, rotation: 1.2);
      final before = jsonEncode(g.toJson());
      final file = await graphicFile(g, store);
      expect(file.name, 'عنوان.svg');
      expect(file.mimeType, 'image/svg+xml');
      expect(utf8.decode(file.bytes), svg);
      expect(jsonEncode(g.toJson()), before);
    },
  );
  test(
    'group ZIP keeps independently editable SVGs and unique safe names',
    () async {
      final result = await selectedGraphicFiles([
        Graphic(name: '../same.svg', svg: svg, groupId: 'g'),
        Graphic(name: '../same.svg', svg: svg, groupId: 'g'),
      ], store);
      final files = ZipDecoder().decodeBytes(result.bytes).files;
      expect(result.mimeType, 'application/zip');
      expect(files.length, 2);
      expect(files.map((f) => f.name).toSet().length, 2);
      for (final f in files) {
        expect(f.name.contains('/'), false);
        expect(utf8.decode(f.content), svg);
      }
    },
  );
  test(
    'PNG retains original bytes; cropped region saves only its own pixels',
    () async {
      final recorder = ui.PictureRecorder();
      ui.Canvas(recorder).drawRect(
        const ui.Rect.fromLTWH(0, 0, 20, 10),
        ui.Paint()..color = const ui.Color(0xff00ff00),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(20, 10);
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      final g = Graphic(
        name: 'image.png',
        sourceJson: {
          rasterArtworkKey: {'png': base64Encode(bytes)},
        },
      );
      final full = await graphicFile(g, store);
      expect(full.bytes, bytes);
      expect(full.name, 'image.png');
      final cropped = await graphicFile(
        g.copyWith(
          sourceJson: {
            rasterArtworkKey: {
              'png': base64Encode(bytes),
              'crop': [0.5, 0, 0.5, 1],
            },
          },
        ),
        store,
      );
      final codec = await ui.instantiateImageCodec(cropped.bytes);
      final cut = (await codec.getNextFrame()).image;
      expect(cut.width, 10);
      expect(cut.height, 10);
      cut.dispose();
      codec.dispose();
      image.dispose();
      picture.dispose();
    },
  );
  test(
    'text and empty selections are not silently converted to raster files',
    () async {
      expect(canSaveGraphicFile(Graphic(text: 'hello')), false);
      await expectLater(selectedGraphicFiles([], store), throwsStateError);
      await expectLater(
        selectedGraphicFiles([Graphic(text: 'hello')], store),
        throwsStateError,
      );
    },
  );
}
