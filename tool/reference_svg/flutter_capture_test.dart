import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:crypto/crypto.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/svg_contours.dart';

void main() => captureSvgReference(
  captureFrames: const bool.fromEnvironment('SVG_REFERENCE_FRAMES'),
  inputPath: const String.fromEnvironment(
    'SVG_REFERENCE_INPUT',
    defaultValue: 'tool/reference_svg/cases.json',
  ),
  outputPath: const String.fromEnvironment(
    'SVG_REFERENCE_OUTPUT',
    defaultValue: 'artifacts/svg-reference/flutter.json',
  ),
);

void captureSvgReference({
  required String inputPath,
  required String outputPath,
  bool compareRepeatedVertices = false,
  bool captureFrames = false,
}) {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('capture actual Flutter bounds and contour measurements', () async {
    final input = File(inputPath).readAsBytesSync();
    final cases = jsonDecode(utf8.decode(input)) as List;
    List<double>? bounds(Rect? r) =>
        r == null ? null : [r.left, r.top, r.right, r.bottom];
    final results = <Map<String, Object?>>[];
    for (final item in cases) {
      Rect? geometry, paint;
      final lengths = <double>[];
      final result = SvgContours.parse(
        item['svg'] as String,
        // This harness paints the unprocessed compiler picture below. Keep its
        // baseline bounds paired with that same renderer, not settled outlines.
        resolveSettledBounds: false,
        onBounds: (g, p) {
          geometry = geometry?.expandToInclude(g) ?? g;
          paint = paint?.expandToInclude(p) ?? p;
        },
        onStrokeLengths: lengths.addAll,
      );
      expect(result.$2, isEmpty, reason: item['id'] as String);
      expect(paint, isNotNull);
      expect(bounds(paint)!.every((value) => value.isFinite), isTrue);
      final picture = await vg.loadPicture(
        SvgStringLoader(item['svg'] as String),
        null,
      );
      final recorder = PictureRecorder();
      Canvas(recorder)
        ..scale(4)
        ..drawPicture(picture.picture);
      final scaled = recorder.endRecording();
      final image = await scaled.toImage(1600, 1200);
      final pixels = (await image.toByteData())!;
      if (captureFrames) {
        final frame = File(
          '${File(outputPath).parent.path}/frames/${results.length.toString().padLeft(4, '0')}.png',
        );
        frame.parent.createSync(recursive: true);
        frame.writeAsBytesSync(
          (await image.toByteData(format: ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
      }
      var left = 1600, top = 1200, right = -1, bottom = -1;
      for (var y = 0; y < 1200; y++) {
        for (var x = 0; x < 1600; x++) {
          if (pixels.getUint8((y * 1600 + x) * 4 + 3) <= 16) continue;
          if (x < left) left = x;
          if (y < top) top = y;
          if (x > right) right = x;
          if (y > bottom) bottom = y;
        }
      }
      expect(
        paint!.inflate(.5).contains(Offset(left / 4, top / 4)),
        isTrue,
        reason: '${item['id']}: painted pixels escape upper bounds',
      );
      expect(
        paint!.inflate(.5).contains(Offset((right + 1) / 4, (bottom + 1) / 4)),
        isTrue,
        reason: '${item['id']}: painted pixels escape lower bounds',
      );
      image.dispose();
      scaled.dispose();
      picture.picture.dispose();
      results.add({
        if (captureFrames)
          'frameFile':
              'frames/${results.length.toString().padLeft(4, '0')}.png',
        'pixelBounds': right < 0
            ? null
            : [left / 4, top / 4, (right + 1) / 4, (bottom + 1) / 4],
        'id': item['id'],
        'paintBounds': bounds(paint),
        'geometryBounds': bounds(geometry),
        'timingLengths': lengths,
        // Per-contour equal arc-length fractions in document coordinates.
        'contourSamples': result.$1
            .expand((p) => p.computeMetrics())
            .map(
              (m) => [
                for (var i = 0; i <= 100; i++)
                  if (m.getTangentForOffset(m.length * i / 100)
                      case final tangent?)
                    [tangent.position.dx, tangent.position.dy],
              ],
            )
            .toList(),
        'contourLengths': result.$1
            .expand((p) => p.computeMetrics())
            .map((m) => m.length)
            .toList(),
      });
    }
    if (compareRepeatedVertices) {
      final byId = {for (final row in results) row['id'] as String: row};
      var pairCount = 0;
      for (final row in results) {
        final id = row['id'] as String;
        if (!id.contains('-plain-')) continue;
        final repeated = byId[id.replaceFirst('-plain-', '-repeat-')];
        expect(repeated, isNotNull, reason: id);
        for (final field in ['paintBounds', 'pixelBounds', 'timingLengths']) {
          expect(repeated![field], row[field], reason: '$id: $field');
        }
        pairCount++;
      }
      expect(pairCount * 2, results.length);
      expect(pairCount, greaterThan(0));
    }
    final output = File(outputPath);
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'schema': 1,
        'inputSha256': sha256.convert(input).toString(),
        'runtime': Platform.version,
        'os': Platform.operatingSystemVersion,
        'cases': results,
      }),
    );
    expect(cases, isNotEmpty);
    expect(results, hasLength(cases.length));
  });
}
