import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/rendering/export_timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'graphite persists, renders in preview/export and preserves final colors',
    () async {
      expect(ProjectSettings.fromJson({}).strokeColor, 0xff000000);
      for (final color in [0xff000000, 0xff555555, 0xffe53935]) {
        final settings = ProjectSettings.fromJson(
          ProjectSettings(hand: 4, strokeColor: color, strokeWidth: 4).toJson(),
        );
        expect(settings.strokeColor, color);
        final store = ArtworkStore();
        try {
          final plan = await ProjectPlan.build(
            DoodleProject(
              settings: settings,
              scenes: [
                Scene(
                  graphics: [
                    Graphic(
                      svg: '<svg width="100" height="20"><path d="M0 10H100" fill="none" stroke="#1e88e5" stroke-width="4"/></svg>',
                      width: 100,
                      height: 20,
                      duration: 1,
                    ),
                  ],
                ),
              ],
            ),
            store,
          );
          final renderer = DoodleRenderer(store);
          final preview = await renderer.frame(plan, .5, scale: 1);
          final export = await renderer.frame(
            plan,
            .5,
            scale: 1,
            exportSample: const ExportSample(.5, sceneIndex: 0, sceneTime: .5),
          );
          final completed = await renderer.frame(plan, 1, scale: 1);
          try {
            final p = (await preview.toByteData())!.buffer.asUint8List();
            expect((await export.toByteData())!.buffer.asUint8List(), p);
            bool hasColor(List<int> bytes, int rgb) {
              for (var i = 0; i < bytes.length; i += 4) {
                if (bytes[i] == ((rgb >> 16) & 255) &&
                    bytes[i + 1] == ((rgb >> 8) & 255) &&
                    bytes[i + 2] == (rgb & 255) &&
                    bytes[i + 3] == 255) {
                  return true;
                }
              }
              return false;
            }

            expect(hasColor(p, color), isTrue);
            expect(
              hasColor(
                (await completed.toByteData(format: ImageByteFormat.rawRgba))!
                    .buffer
                    .asUint8List(),
                0xff1e88e5,
              ),
              isTrue,
            );
            expect(plan.duration, 1);
          } finally {
            preview.dispose();
            export.dispose();
            completed.dispose();
          }
        } finally {
          await store.dispose();
        }
      }
    },
  );
}
