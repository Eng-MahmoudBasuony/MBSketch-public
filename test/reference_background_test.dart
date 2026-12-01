import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/reference_studio/application/processing/reference_background.dart';
import 'package:mbsketch/features/reference_studio/data/reference_vectorizer_io.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('only connected neutral paper clears; interior white, colour and shadow survive', () {
    final raw = Uint8List(9 * 9 * 4)..fillRange(0, 9 * 9 * 4, 255);
    void put(int x, int y, List<int> color) =>
        raw.setRange((y * 9 + x) * 4, (y * 9 + x) * 4 + 4, color);
    for (var n = 2; n <= 6; n++) {
      put(n, 2, [0, 0, 0, 255]);
      put(n, 6, [0, 0, 0, 255]);
      put(2, n, [0, 0, 0, 255]);
      put(6, n, [0, 0, 0, 255]);
    }
    put(0, 3, [240, 240, 240, 255]);
    put(0, 4, [210, 210, 210, 255]);
    put(0, 5, [225, 245, 255, 255]);
    put(0, 6, [120, 180, 200, 128]);
    final before = Uint8List.fromList(raw);
    final result = clearExteriorPaper({'pixels': raw, 'width': 9, 'height': 9});
    List<int> at(int x, int y) =>
        result.sublist((y * 9 + x) * 4, (y * 9 + x) * 4 + 4);
    expect(at(0, 0), [0, 0, 0, 0]);
    expect(at(0, 3), [0, 0, 0, 0]);
    expect(at(4, 4), [255, 255, 255, 255]);
    expect(at(0, 4), [210, 210, 210, 255]);
    expect(at(0, 5), [225, 245, 255, 255]);
    expect(at(0, 6), [120, 180, 200, 128]);
    expect(raw, before);
  });
  test(
    'native SVG is transparent outside and retains enclosed white and dark ink',
    () async {
      if (!Platform.isMacOS) return;
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawColor(const Color(0xfffafafa), BlendMode.src);
      canvas.drawRect(
        const Rect.fromLTWH(10, 10, 60, 40),
        Paint()..color = const Color(0xff202020),
      );
      canvas.drawRect(
        const Rect.fromLTWH(14, 14, 52, 32),
        Paint()..color = const Color(0xffffffff),
      );
      canvas.drawRect(
        const Rect.fromLTWH(20, 20, 12, 12),
        Paint()..color = const Color(0xff2277cc),
      );
      final pic = recorder.endRecording();
      final original = await pic.toImage(80, 60);
      final png = (await original.toByteData(format: ImageByteFormat.png))!
          .buffer
          .asUint8List();
      final root = await Directory.systemTemp.createTemp(
        'transparent-trace-test',
      );
      addTearDown(() => root.delete(recursive: true));
      final svg = await LocalReferenceVectorizer(supportDirectory: root)
          .trace(png);
      expect(svg, isNot(contains('<image')));
      final store = ArtworkStore();
      addTearDown(store.dispose);
      final art = await store.load(Graphic(svg: svg));
      final image = await art.picture.toImage(80, 60);
      final bytes = (await image.toByteData())!.buffer.asUint8List();
      List<int> at(int x, int y) =>
          bytes.sublist((y * 80 + x) * 4, (y * 80 + x) * 4 + 4);
      expect(at(2, 2)[3], 0);
      expect(at(40, 30), [255, 255, 255, 255]);
      expect(at(25, 25), [34, 119, 204, 255]);
      expect(at(11, 30), [32, 32, 32, 255]);
      expect(art.paths, isNotEmpty);
      // Render the SVG against a coloured board for a manual artifact check.
      final check = PictureRecorder();
      final c = Canvas(check)
        ..drawColor(const Color(0xff80a080), BlendMode.src);
      art.paint(c, usePreviewCache: false);
      final checkPic = check.endRecording(),
          checkImage = await checkPic.toImage(80, 60);
      await File('/tmp/mbsketch-transparent-check.png').writeAsBytes(
        (await checkImage.toByteData(format: ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
      checkImage.dispose();
      checkPic.dispose();
      image.dispose();
      original.dispose();
      pic.dispose();
    },
  );
}
