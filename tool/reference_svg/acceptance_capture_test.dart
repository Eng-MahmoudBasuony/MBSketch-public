import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_wpf_joins.dart';
import 'package:mbsketch/core/rendering/stroke_reveal.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:crypto/crypto.dart';

Future<List<int>> raster(Picture picture, {int width = 1600, int height = 1200}) async {
  final r = PictureRecorder();
  Canvas(r)
    ..scale(4)
    ..drawPicture(picture);
  final p = r.endRecording();
  final image = await p.toImage(width, height);
  final bytes = (await image.toByteData())!.buffer.asUint8List();
  image.dispose();
  p.dispose();
  return bytes;
}

Future<List<int>> reference(String path) async {
  final codec = await instantiateImageCodec(File(path).readAsBytesSync());
  final im = (await codec.getNextFrame()).image;
  final bytes = (await im.toByteData())!.buffer.asUint8List();
  im.dispose();
  codec.dispose();
  return bytes;
}

int difference(List<int> a, List<int> b) {
  var result = 0;
  for (var i = 3; i < a.length; i += 4) {
    if ((a[i] > 16) != (b[i] > 16)) result++;
  }
  return result;
}

void main() => captureAcceptance();
void captureAcceptance({
  String root = 'tool/reference_svg/evidence/windows-34660597939',
  String inputPath = 'tool/reference_svg/acceptance-cases.json',
  String outputPath = 'artifacts/svg-reference/acceptance/measurements.json',
  bool verify = true,
}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'measure settled and animation acceptance against real WPF frames',
    () async {
      final cases = jsonDecode(File(inputPath).readAsStringSync()) as List;
      final capture = jsonDecode(File('$root/wpf.json').readAsStringSync());
      expect(
        capture['inputSha256'],
        sha256.convert(File(inputPath).readAsBytesSync()).toString(),
      );
      final rows = <Map<String, dynamic>>[];
      for (final item in cases.where((r) => r['text'] == null)) {
        final ref = (capture['cases'] as List).singleWhere(
          (r) => r['id'] == item['id'],
        );
        final source = item['svg'] as String;
        final target = await reference('$root/${ref['frameFile']}');
        final raw = await vg.loadPicture(SvgStringLoader(source), null);
        final corrected = await vg.loadPicture(
          SvgStringLoader(resolveWpfStraightJoins(source)),
          null,
        );
        final baseline = difference(await raster(raw.picture), target);
        final settled = difference(await raster(corrected.picture), target);
        raw.picture.dispose();
        corrected.picture.dispose();
        final lengths = <double>[];
        Rect? rawBounds;
        final paths = SvgContours.parse(
          source,
          resolveSettledBounds: false,
          onStrokeLengths: lengths.addAll,
          onBounds: (_, paint) =>
              rawBounds = rawBounds?.expandToInclude(paint) ?? paint,
        ).$1;
        final metrics = paths.expand((p) => p.computeMetrics()).toList();
        final animations = <Map<String, dynamic>>[];
        for (final frame in ref['animation']) {
          final r = PictureRecorder();
          final c = Canvas(r);
          for (var i = 0; i < metrics.length; i++) {
            c.drawPath(
              revealStroke(
                metrics[i],
                lengths[i],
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
          final p = r.endRecording();
          animations.add({
            'fraction': frame['fraction'],
            'difference': difference(
              await raster(p),
              await reference('$root/${frame['frameFile']}'),
            ),
          });
          p.dispose();
        }
        final store = ArtworkStore();
        final art = await store.load(Graphic(svg: source));
        final rb = (ref['paintBounds'] as List).cast<num>();
        final sizeError = [
          (art.size.width - (rb[2] - rb[0])).abs(),
          (art.size.height - (rb[3] - rb[1])).abs(),
        ];
        final rawSizeError = [
          (rawBounds!.width - (rb[2] - rb[0])).abs(),
          (rawBounds!.height - (rb[3] - rb[1])).abs(),
        ];
        if (verify) {
          expect(
            art.strokeLengths,
            lengths,
            reason: '${item['id']}: original timing',
          );
          expect(
            settled,
            lessThanOrEqualTo(baseline),
            reason: '${item['id']}: settled regression',
          );
          for (final frame in animations) {
            expect(
              frame['difference'],
              lessThanOrEqualTo(300),
              reason:
                  '${item['id']}: local figure fraction ${frame['fraction']}',
            );
          }
          if ((item['id'] as String).startsWith('dashed')) {
            expect(
              settled,
              lessThanOrEqualTo(400),
              reason: '${item['id']}: WPF pixels',
            );
            for (var axis = 0; axis < 2; axis++) {
              expect(
                sizeError[axis],
                lessThanOrEqualTo(rawSizeError[axis] + .0001),
                reason: '${item['id']}: bounds regression',
              );
            }
          } else if (!(item['id'] as String).startsWith('quadratic') &&
              !(item['id'] as String).startsWith('smooth-q')) {
            expect(
              sizeError.every((v) => v <= .3),
              isTrue,
              reason: '${item['id']}: bounds',
            );
          }
        }
        await store.dispose();
        rows.add({
          'sizeError': sizeError,
          'rawSizeError': rawSizeError,
          'id': item['id'],
          'baseline': baseline,
          'settled': settled,
          'animation': animations,
        });
      }
      final file = File(outputPath)..parent.createSync(recursive: true);
      file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
    },
  );
}
