import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/element_exit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'shared scene ink retains pre-extraction intermediate and completed pixels',
    () async {
      final store = ArtworkStore();
      addTearDown(store.dispose);
      await store.loadHands();
      final settings = const ProjectSettings(
        videoWidth: 256,
        videoHeight: 144,
        hand: 0,
        transition: Transition.none,
      );
      final graphics = [
        Graphic(
          id: 'frame',
          x: 50,
          y: 50,
          width: 240,
          height: 150,
          duration: 1,
          svg: '<svg xmlns="http://www.w3.org/2000/svg" width="240" height="150"><path d="M5 5H235V145H5Z" fill="white" stroke="black" stroke-width="4"/><path d="M20 50H210M20 90H150" fill="none" stroke="#2460ed" stroke-width="5"/></svg>',
        ),
        ElementExitSettings.apply(
          Graphic(
            id: 'arrow',
            x: 350,
            y: 130,
            width: 200,
            height: 100,
            duration: 1,
            svg: '<svg xmlns="http://www.w3.org/2000/svg" width="200" height="100"><path d="M5 50H180M145 15L180 50L145 85" fill="none" stroke="#328842" stroke-width="5"/></svg>',
          ),
          const ElementExitSettings(
            hold: .3,
            duration: .4,
            motion: ExitMotion.slide,
          ),
        ),
      ];
      final plan = await ProjectPlan.build(
        DoodleProject(
          settings: settings,
          scenes: [
            Scene(
              id: 'scene',
              graphics: graphics,
              cameras: [
                CameraMove(
                  id: 'camera',
                  start: 0,
                  end: 1,
                  fromX: 480,
                  fromY: 270,
                  toX: 500,
                  toY: 250,
                  fromZoom: 1,
                  toZoom: 1.1,
                ),
              ],
              holdDuration: 2,
            ),
          ],
        ),
        store,
      );
      final renderer = DoodleRenderer(store);
      final hashes = <String, String>{};
      for (final time in [0.0, .25, .6, 1.0, 1.3, 1.8, 2.4, 2.8, 4.0]) {
        final image = await renderer.frame(plan, time);
        try {
          hashes[time.toString()] = sha256
              .convert(
                (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
                    .buffer
                    .asUint8List(),
              )
              .toString();
        } finally {
          image.dispose();
        }
      }
      final fixture = File(
        'test/fixtures/video_annotation/pre-extraction-render.json',
      );
      if (const bool.fromEnvironment('WRITE_VIDEO_RENDER_BASELINE')) {
        if (fixture.existsSync()) {
          throw StateError(
            'Baseline already exists; never overwrite a verified regression.',
          );
        }
        await fixture.writeAsString(
          '${const JsonEncoder.withIndent('  ').convert(hashes)}\n',
        );
      } else {
        expect(hashes, jsonDecode(await fixture.readAsString()));
      }
    },
  );
}
