import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'square-cap WPF joins preserve timing and match captured silhouettes',
    () async {
      final cases = jsonDecode(
        File('tool/reference_svg/evidence/windows-34620300357/join-cases.json')
            .readAsStringSync(),
      ) as List;
      final selected = cases
          .where(
            (c) =>
                c['id'].startsWith('identity-') &&
                c['id'].contains('-square-') &&
                !c['id'].contains('-round-') &&
                c['id'].endsWith('-1'),
          )
          .toList();
      expect(selected.length, 4);
      final referenceRoot = Directory(
        'tool/reference_svg/evidence/windows-34620300357',
      );
      final reference = jsonDecode(
        File('${referenceRoot.path}/wpf-joins.json').readAsStringSync(),
      );
      final indexed = {for (final row in reference['cases']) row['id']: row};
      final measurements = <Map<String, Object>>[];
      final outputDir = Directory('artifacts/svg-reference/wpf-square-join-fix')
        ..createSync(recursive: true);
      for (var i = 0; i < selected.length; i++) {
        final source = selected[i]['svg'] as String;
        final corrected = resolveWpfStraightJoins(source);
        expect(
          corrected == source,
          selected[i]['id'] == 'identity-plain-square-bevel-1',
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
        // Retain the existing 70-pixel raster-difference ceiling. Dimensions
        // above are checked independently at 0.00001 document units.
        expect(
          silhouetteDifference,
          lessThanOrEqualTo(70),
          reason: '${selected[i]['id']}: $silhouetteDifference pixels',
        );
        measurements.add({
          'id': selected[i]['id'],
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
    },
  );
}
