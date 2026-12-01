import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'larger miters preserve Windows bounds and improve silhouette error',
    () async {
      final cases = jsonDecode(
        File('tool/reference_svg/large-miter-cases.json').readAsStringSync(),
      ) as List;
      final selected = cases;
      expect(selected.length, 18);
      final referenceRoot = Directory(
        'tool/reference_svg/evidence/windows-34636983593',
      );
      final reference = jsonDecode(
        File('${referenceRoot.path}/wpf.json').readAsStringSync(),
      );
      final indexed = {for (final row in reference['cases']) row['id']: row};
      final measurements = <Map<String, Object>>[];
      final outputDir = Directory('artifacts/svg-reference/wpf-large-miter-fix')
        ..createSync(recursive: true);
      for (var i = 0; i < selected.length; i++) {
        final source = selected[i]['svg'] as String;
        final corrected = resolveWpfStraightJoins(source);
        expect(corrected, isNot(source));
        expect(
          indexed[selected[i]['id']]['pens'].single['limit'],
          int.parse((selected[i]['id'] as String).split('-').last),
        );
        final store = ArtworkStore();
        final graphic = Graphic(svg: source);
        final art = await store.load(graphic);
        final lengths = <double>[];
        SvgContours.parse(source, onStrokeLengths: lengths.addAll);
        expect(art.strokeLengths, lengths);
        expect(graphic.svg, source);
        final expectedBounds =
            (indexed[selected[i]['id']]['paintBounds'] as List).cast<num>();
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
          ..translate(
            expectedBounds[0].toDouble(),
            expectedBounds[1].toDouble(),
          )
          ..drawPicture(art.picture);
        final output = recorder.endRecording();
        final image = await output.toImage(1600, 1200);
        final pixels = (await image.toByteData())!;
        final codec = await instantiateImageCodec(
          File(
            '${referenceRoot.path}/${indexed[selected[i]['id']]['frameFile']}',
          ).readAsBytesSync(),
        );
        final target = (await codec.getNextFrame()).image;
        final expected = (await target.toByteData())!;
        var silhouetteDifference = 0;
        for (var p = 3; p < pixels.lengthInBytes; p += 4) {
          if ((pixels.getUint8(p) > 16) != (expected.getUint8(p) > 16)) {
            silhouetteDifference++;
          }
        }
        final raw = await vg.loadPicture(SvgStringLoader(source), null);
        final rawRecorder = PictureRecorder();
        Canvas(rawRecorder)
          ..scale(4)
          ..drawPicture(raw.picture);
        final rawPicture = rawRecorder.endRecording();
        final rawImage = await rawPicture.toImage(1600, 1200);
        final rawBytes = (await rawImage.toByteData())!;
        var baselineDifference = 0;
        for (var p = 3; p < rawBytes.lengthInBytes; p += 4) {
          if ((rawBytes.getUint8(p) > 16) != (expected.getUint8(p) > 16)) {
            baselineDifference++;
          }
        }
        rawImage.dispose();
        rawPicture.dispose();
        raw.picture.dispose();
        final needsCorrection =
            selected[i]['id'].contains('-True-') ||
            selected[i]['id'].endsWith('-2');
        expect(
          silhouetteDifference,
          needsCorrection
              ? lessThan(baselineDifference)
              : lessThanOrEqualTo(baselineDifference),
        );
        measurements.add({
          'id': selected[i]['id'],
          'silhouetteChangedPixelsAbove16': silhouetteDifference,
          'baselineSilhouetteChangedPixelsAbove16': baselineDifference,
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
    },
  );
}
