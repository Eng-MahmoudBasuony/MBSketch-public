import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('settled SVG respects dash phase and restarts each subpath', () async {
    for (final offset in [0, 5, -15, 25]) {
      final picture = await vg.loadPicture(
        SvgStringLoader(
          '<svg xmlns="http://www.w3.org/2000/svg" width="140" height="50"><path d="M10 10H115 M10 30H115" fill="none" stroke="black" stroke-width="4" stroke-dasharray="10 10" stroke-dashoffset="$offset"/></svg>',
        ),
        null,
      );
      final image = await picture.picture.toImage(140, 50);
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!;
      for (final y in [10, 30]) {
        expect(bytes.getUint8((y * 140 + 12) * 4 + 3), 255);
        expect(bytes.getUint8((y * 140 + 17) * 4 + 3), offset == 0 ? 255 : 0);
        expect(bytes.getUint8((y * 140 + 22) * 4 + 3), 0);
        expect(bytes.getUint8((y * 140 + 27) * 4 + 3), offset == 0 ? 0 : 255);
      }
      image.dispose();
      picture.picture.dispose();
    }
  });
  test('odd and zero-length dash intervals retain valid rendering', () async {
    Future<List<int>> raster(String pattern, int offset) async {
      final picture = await vg.loadPicture(
        SvgStringLoader(
          '<svg xmlns="http://www.w3.org/2000/svg" width="140" height="30"><path d="M10 10H115" fill="none" stroke="black" stroke-width="4" stroke-dasharray="$pattern" stroke-dashoffset="$offset"/></svg>',
        ),
        null,
      );
      final image = await picture.picture.toImage(140, 30);
      final result = (await image.toByteData())!.buffer.asUint8List().toList();
      image.dispose();
      picture.picture.dispose();
      return result;
    }

    expect(await raster('10', 5), await raster('10 10', 5));
    expect(await raster('0 10 10 0', 0), await raster('10 10', 10));
    expect(await raster('0 0', 0), await raster('none', 0));
  });
  test('nonuniform cubic parameter does not distort dash lengths', () async {
    Future<List<int>> raster(String path) async {
      final picture = await vg.loadPicture(
        SvgStringLoader(
          '<svg xmlns="http://www.w3.org/2000/svg" width="140" height="30"><path d="$path" fill="none" stroke="black" stroke-width="4" stroke-dasharray="10 10"/></svg>',
        ),
        null,
      );
      final image = await picture.picture.toImage(140, 30);
      final bytes = (await image.toByteData())!.buffer.asUint8List().toList();
      image.dispose();
      picture.picture.dispose();
      return bytes;
    }

    expect(
      await raster('M10 10 C10 10 10 10 110 10'),
      await raster('M10 10 L110 10'),
    );
  });
}
