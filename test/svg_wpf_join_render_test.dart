import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('straight WPF joins retain original contours and match captured silhouettes', () async {
    final cases = jsonDecode(
      File('tool/reference_svg/pixel-join-cases.json').readAsStringSync(),
    ) as List;
    final referenceRoot = Directory(
      'tool/reference_svg/evidence/windows-34620300357',
    );
    final reference = jsonDecode(
      File('${referenceRoot.path}/wpf.json').readAsStringSync(),
    );
    final measurements = <Map<String, Object>>[];
    final outputDir = Directory('artifacts/svg-reference/wpf-join-fix')
      ..createSync(recursive: true);
    for (var i = 0; i < cases.length; i++) {
      final source = cases[i]['svg'] as String;
      final corrected = resolveWpfStraightJoins(source);
      expect(corrected == source, i == 1);
      final store = ArtworkStore();
      final graphic = Graphic(svg: source);
      final art = await store.load(graphic);
      final lengths = <double>[];
      SvgContours.parse(source, onStrokeLengths: lengths.addAll);
      expect(art.strokeLengths, lengths);
      expect(graphic.svg, source);
      final expectedBounds = (reference['cases'][i]['paintBounds'] as List)
          .cast<num>();
      expect(
        art.size.width,
        closeTo(expectedBounds[2] - expectedBounds[0], 0.00001),
      );
      expect(
        art.size.height,
        closeTo(expectedBounds[3] - expectedBounds[1], 0.00001),
      );

      final recorder = PictureRecorder();
      Canvas(recorder)
        ..scale(4)
        ..translate(expectedBounds[0].toDouble(), expectedBounds[1].toDouble())
        ..drawPicture(art.picture);
      final output = recorder.endRecording();
      final image = await output.toImage(1600, 1200);
      final pixels = (await image.toByteData())!;
      final codec = await instantiateImageCodec(
        File('${referenceRoot.path}/${reference['cases'][i]['frameFile']}')
            .readAsBytesSync(),
      );
      final target = (await codec.getNextFrame()).image;
      final expected = (await target.toByteData())!;
      var silhouetteDifference = 0;
      for (var p = 3; p < pixels.lengthInBytes; p += 4) {
        if ((pixels.getUint8(p) > 16) != (expected.getUint8(p) > 16)) {
          silhouetteDifference++;
        }
      }
      // Baseline was 593 for miter/repeated bevel; normal bevel differs by 44
      // because WPF and Flutter rasterizers have different antialiasing.
      expect(
        silhouetteDifference,
        lessThanOrEqualTo(70),
        reason: '${cases[i]['id']}: $silhouetteDifference pixels',
      );
      measurements.add({
        'id': cases[i]['id'],
        'silhouetteChangedPixelsAbove16': silhouetteDifference,
      });
      File('${outputDir.path}/$i.png').writeAsBytesSync(
        (await image.toByteData(format: ImageByteFormat.png))!.buffer
            .asUint8List(),
      );
      target.dispose();
      codec.dispose();
      image.dispose();
      output.dispose();
      await store.dispose();
      expect(SvgContours.parse(source).$1, isNotEmpty);
    }
    File('${outputDir.path}/measurements.json')
        .writeAsStringSync(jsonEncode(measurements));
  });
  test('unsupported curves, dash patterns and affine pens preserve source', () {
    const source =
        '<svg><path d="M0 0L20 20L40 0" stroke="black" stroke-width="12" fill="none" stroke-linejoin="miter" stroke-miterlimit="1" stroke-linecap="butt"/></svg>';
    for (final value in [
      source.replaceFirst('L20 20', 'Q10 0 20 20'),
      source.replaceFirst('<path', '<path stroke-dasharray="2 3"'),
      source.replaceFirst('<path', '<path transform="scale(0)"'),
      source.replaceFirst('<path', '<path transform="matrix(1 0 0 0 0 0)"'),
      source.replaceFirst('<path', '<path transform="matrix(1 0 0 1 1e999 0)"'),
      source.replaceFirst('stroke-miterlimit="1"', 'stroke-miterlimit="0"'),
      source.replaceFirst('stroke-miterlimit="1"', ''),
      source.replaceFirst('fill="none"', 'fill="white"'),
      source.replaceFirst('<path', '<path style="opacity:0.5"'),
      source.replaceFirst('M0 0L20 20L40 0', 'M0 0L20 0L0 0'),
    ]) {
      expect(resolveWpfStraightJoins(value), value);
    }
  });
}
