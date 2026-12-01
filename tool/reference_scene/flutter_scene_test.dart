import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:crypto/crypto.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/renderer.dart';

import '../reference_svg/acceptance_capture_test.dart' as capture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('compare composed scene with original SceneTimelineEngine', () async {
    const root = 'tool/reference_scene/evidence/windows-34664627400';
    final data = File('$root/scene-input.json').readAsBytesSync();
    final input = jsonDecode(utf8.decode(data));
    expect(
      input,
      jsonDecode(File('tool/reference_scene/case.json').readAsStringSync()),
    );
    final ref = jsonDecode(File('$root/scene.json').readAsStringSync());
    expect(ref['inputSha256'], sha256.convert(data).toString());
    final source = File('tool/reference_scene/original/SceneTimelineEngine.cs')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    // Git's Windows checkout changes only line endings; accept either exact
    // byte representation, never a changed source body.
    expect([
      sha256.convert(utf8.encode(source)).toString(),
      sha256.convert(utf8.encode(source.replaceAll('\n', '\r\n'))).toString(),
    ], contains(ref['sourceSha256']));
    final scene = Scene(
      graphics: [
        for (final g in input['graphics'])
          Graphic(
            svg: g['svg'],
            x: (g['x'] as num).toDouble(),
            y: (g['y'] as num).toDouble(),
            width: (g['width'] as num).toDouble(),
            height: (g['height'] as num).toDouble(),
            delay: (g['delay'] as num).toDouble(),
            duration: (g['duration'] as num).toDouble(),
          ),
      ],
      cameras: [
        CameraMove(
          start: 1,
          end: 3,
          fromX: 360,
          fromY: 270,
          toX: 360,
          toY: 270,
          fromZoom: 1,
          toZoom: 1.15,
          ease: CameraEase.easeInOut,
        ),
      ],
    );
    const settings = ProjectSettings(
      videoWidth: 720,
      videoHeight: 540,
      strokeWidth: 2,
    );
    final store = ArtworkStore();
    try {
      final plan = await ScenePlan.build(scene, settings, store);
      expect(plan.duration, ref['duration']);
      final rows = <Map<String, dynamic>>[];
      for (final frame in ref['frames']) {
        final recorder = PictureRecorder();
        const output = Size(720, 540);
        final c = Canvas(recorder)..clipRect(Offset.zero & output);
        DoodleRenderer(store).paintScene(
          c,
          settings,
          plan,
          (frame['time'] as num).toDouble(),
          showHand: false,
        );
        final p = recorder.endRecording();
        final a = await capture.raster(p, width: 2880, height: 2160),
            b = await capture.reference('$root/${frame['frameFile']}');
        var difference = 0;
        for (var i = 0; i < a.length; i += 4) {
          if ((a[i] - b[i]).abs() > 16 ||
              (a[i + 1] - b[i + 1]).abs() > 16 ||
              (a[i + 2] - b[i + 2]).abs() > 16) {
            difference++;
          }
        }
        var distantGeometryDifference = 0;
        bool ink(List<int> bytes, int index) =>
            bytes[index] < 240 ||
            bytes[index + 1] < 240 ||
            bytes[index + 2] < 240;
        for (var y = 0; y < 2160; y++) {
          for (var x = 0; x < 2880; x++) {
            final index = (y * 2880 + x) * 4;
            final ai = ink(a, index), bi = ink(b, index);
            if (ai == bi) continue;
            final target = ai ? b : a;
            var nearby = false;
            for (var dy = -2; dy <= 2 && !nearby; dy++) {
              for (var dx = -2; dx <= 2; dx++) {
                final px = x + dx, py = y + dy;
                if (px >= 0 &&
                    px < 2880 &&
                    py >= 0 &&
                    py < 2160 &&
                    ink(target, (py * 2880 + px) * 4)) {
                  nearby = true;
                  break;
                }
              }
            }
            if (!nearby) distantGeometryDifference++;
          }
        }
        // Four-times raster: two pixels are half a document unit. This gate
        // catches the former missing closing-edge reveal (654/1160 distant
        // pixels) while retaining measured WPF/Skia edge raster differences.
        expect(
          distantGeometryDifference,
          lessThanOrEqualTo(8),
          reason: 'scene geometry at ${frame['time']}s',
        );
        expect(
          difference,
          lessThanOrEqualTo(1500),
          reason: 'scene RGB at ${frame['time']}s',
        );
        final render = PictureRecorder();
        Canvas(render)
          ..scale(4)
          ..drawPicture(p);
        final renderPicture = render.endRecording();
        final image = await renderPicture.toImage(2880, 2160);
        final out = File(
          'artifacts/svg-reference/acceptance/scene-${rows.length}.png',
        )..parent.createSync(recursive: true);
        out.writeAsBytesSync(
          (await image.toByteData(format: ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
        image.dispose();
        renderPicture.dispose();
        rows.add({
          'time': frame['time'],
          'difference': difference,
          'distantGeometryDifference': distantGeometryDifference,
        });
        p.dispose();
      }
      final file = File(
        'artifacts/svg-reference/acceptance/scene-measurements.json',
      )..parent.createSync(recursive: true);
      file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
    } finally {
      await store.dispose();
    }
  });
}
