import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('dash intervals transform with their path, including shear and reflection', () async {
    Future<List<int>> raster(
      String path,
      String style,
      String transform,
    ) async {
      final picture = await vg.loadPicture(
        SvgStringLoader(
          '<svg xmlns="http://www.w3.org/2000/svg" width="300" height="100"><path d="$path" transform="$transform" fill="none" stroke="black" stroke-width="4" $style/></svg>',
        ),
        null,
      );
      final image = await picture.picture.toImage(300, 100);
      final bytes = (await image.toByteData(format: ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List()
          .toList();
      image.dispose();
      picture.picture.dispose();
      return bytes;
    }

    for (final transform in [
      'matrix(1 0 0 1 0 0)',
      'matrix(2 0 0 2 0 0)',
      'matrix(2 .2 -.3 .7 20 20)',
      'matrix(-2 .2 -.3 .7 270 20)',
    ]) {
      expect(
        await raster('M10 10H110', 'stroke-dasharray="10 10"', transform),
        await raster(
          'M10 10H20 M30 10H40 M50 10H60 M70 10H80 M90 10H100',
          '',
          transform,
        ),
        reason: transform,
      );
      expect(
        await raster(
          'M10 10H110',
          'stroke-dasharray="10 10" stroke-dashoffset="5"',
          transform,
        ),
        await raster(
          'M10 10H15 M25 10H35 M45 10H55 M65 10H75 M85 10H95 M105 10H110',
          '',
          transform,
        ),
        reason: transform,
      );
    }
  });
}
