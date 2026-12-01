import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/stroke_reveal.dart';
import 'package:crypto/crypto.dart';

import 'acceptance_capture_test.dart' as capture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('measure bundled font text against identical WPF font', () async {
    const root = 'tool/reference_svg/evidence/windows-34661193599';
    final refs = jsonDecode(File('$root/wpf.json').readAsStringSync());
    final input =
        jsonDecode(File('$root/cases.json').readAsStringSync()) as List;
    final store = ArtworkStore();
    final rows = <Map<String, dynamic>>[];
    try {
      for (final item in input.where((r) => r['text'] != null)) {
        final ref = (refs['cases'] as List).singleWhere(
          (r) => r['id'] == item['id'],
        );
        final art = await store.load(
          Graphic(
            text: item['text'],
            font: 'Noto Sans',
            fontSize: 48,
            fontData: base64Encode(
              File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync(),
            ),
          ),
        );
        final r = PictureRecorder();
        Canvas(r)
          ..translate(20, 20)
          ..drawPicture(art.picture);
        final p = r.endRecording();
        expect(
          ref['fontProbe']['sha256'],
          sha256
              .convert(
                File('assets/fonts/NotoSans-Regular.ttf').readAsBytesSync(),
              )
              .toString(),
        );
        var maxPositionError = 0.0;
        final figures = ref['figures'] as List;
        expect(art.metrics.length, figures.length);
        for (var index = 0; index < figures.length; index++) {
          final f = figures[index];
          final refPath = Path()
            ..moveTo(
              (f['start'][0] as num).toDouble(),
              (f['start'][1] as num).toDouble(),
            );
          for (final segment in f['segments']) {
            for (final point in segment) {
              refPath.lineTo(
                (point[0] as num).toDouble(),
                (point[1] as num).toDouble(),
              );
            }
          }
          if (f['closed'] == true) refPath.close();
          final expected = refPath.computeMetrics().single,
              actual = art.metrics[index];
          for (var i = 0; i <= 100; i++) {
            final error =
                (actual.getTangentForOffset(actual.length * i / 100)!.position +
                        const Offset(20, 20) -
                        expected
                            .getTangentForOffset(expected.length * i / 100)!
                            .position)
                    .distance;
            if (error > maxPositionError) maxPositionError = error;
          }
        }
        final animation = <Map<String, dynamic>>[];
        for (final frame in ref['animation']) {
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder)..translate(20, 20);
          for (var i = 0; i < art.metrics.length; i++) {
            canvas.drawPath(
              revealStroke(
                art.metrics[i],
                art.strokeLengths[i],
                2,
                (frame['fraction'] as num).toDouble(),
              ),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2
                ..strokeCap = StrokeCap.butt
                ..strokeJoin = StrokeJoin.miter
                ..strokeMiterLimit = 10
                ..color = const Color(0xff000000),
            );
          }
          final picture = recorder.endRecording();
          animation.add({
            'fraction': frame['fraction'],
            'difference': capture.difference(
              await capture.raster(picture),
              await capture.reference('$root/${frame['frameFile']}'),
            ),
          });
          picture.dispose();
        }
        expect(maxPositionError, lessThanOrEqualTo(.001), reason: item['id']);
        final rb = (ref['paintBounds'] as List).cast<num>();
        expect(art.size.width, closeTo(rb[2] - rb[0], .001));
        expect(art.size.height, closeTo(rb[3] - rb[1], .001));
        for (final frame in animation) {
          expect(
            frame['difference'],
            lessThanOrEqualTo(1200),
            reason: '${item['id']}: ${frame['fraction']}',
          );
        }
        rows.add({
          'maxPositionError': maxPositionError,
          'animation': animation,
          'id': item['id'],
          'size': [art.size.width, art.size.height],
          'wpfBounds': ref['paintBounds'],
          'pixelDifference': capture.difference(
            await capture.raster(p),
            await capture.reference('$root/${ref['frameFile']}'),
          ),
        });
        p.dispose();
      }
    } finally {
      await store.dispose();
    }
    File('artifacts/svg-reference/acceptance/text-measurements.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
  });
}
