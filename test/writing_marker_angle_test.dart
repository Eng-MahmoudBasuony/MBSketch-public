import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/renderer.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/widgets/drawing_hand_preview.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'only writing marker rotates; nib stays fixed and measured axes align',
    () {
      final hand = additionalHands[2];
      expect(hand.asset, 'hand-writing-marker');
      expect(hand.tip, const Offset(250, 111));
      final axis = hand.rotate(const Offset(622, 371));
      expect(
        math.atan2(axis.dy, axis.dx),
        closeTo(math.atan2(589, 378), 1e-12),
      );
      for (var i = 0; i < additionalHands.length; i++) {
        if (i != 2) expect(additionalHands[i].rotation, 0);
        expect(
          ProjectSettings.fromJson(ProjectSettings(hand: i + 6).toJson()).hand,
          i + 6,
        );
      }
      for (final zoom in [.1, .2, 1.0, 2.0, 8.0]) {
        const point = Offset(81.125, -12.875);
        final rect = hand.placement(
          Offset.zero,
          displaySize: hand.sourceSize * zoom,
        );
        expect(
          (point + hand.rotate(rect.topLeft + hand.tip * zoom) - point)
              .distance,
          lessThan(1e-9),
        );
      }
    },
  );

  test('renderer rotates original pixels around the nib without moving the artwork', () async {
    final store = ArtworkStore();
    addTearDown(store.dispose);
    await store.loadHands();
    final settings = const ProjectSettings(hand: 8);
    final project = DoodleProject(
      settings: settings,
      scenes: [
        Scene(
          graphics: [
            Graphic(
              svg: '<svg width="100" height="100"><path d="M0 0 L100 100"/></svg>',
              x: 100,
              y: 100,
              width: 100,
              height: 100,
              duration: 2,
            ),
          ],
        ),
      ],
    );
    final plan = await ProjectPlan.build(project, store);
    final renderer = DoodleRenderer(store);
    final actual = await renderer.frame(plan, 1, scale: 1);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    renderer.paintProject(canvas, settings.size, plan, 1, hideHand: true);
    final size = store.handSizes[8]!;
    canvas.translate(150, 150);
    canvas.rotate(math.atan2(589, 378) - math.atan2(371, 622));
    canvas.drawImageRect(
      store.hands[8]!,
      const Rect.fromLTWH(0, 0, 1536, 1024),
      Rect.fromLTWH(
        -250 * size.width / 1536,
        -111 * size.height / 1024,
        size.width,
        size.height,
      ),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final expected = await picture.toImage(actual.width, actual.height);
    expect(
      (await actual.toByteData())!.buffer.asUint8List(),
      (await expected.toByteData())!.buffer.asUint8List(),
    );
    await Directory('artifacts/hand-orientation').create(recursive: true);
    await File('artifacts/hand-orientation/writing-marker-render.png')
        .writeAsBytes(
          (await actual.toByteData(format: ui.ImageByteFormat.png))!.buffer
              .asUint8List(),
        );
    actual.dispose();
    expected.dispose();
    picture.dispose();
  });

  testWidgets('rotated thumbnail fits without clipping beside the light hand', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: RepaintBoundary(
              key: key,
              child: Container(
                color: const Color(0xff202127),
                width: 600,
                height: 350,
                child: Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Image.asset(
                          'assets/hands/Light-Skin.png',
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: DrawingHandPreview(hand: additionalHands[2]),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/hands/Light-Skin.png'),
        key.currentContext!,
      );
      await precacheImage(
        const AssetImage('assets/hands/hand-writing-marker.png'),
        key.currentContext!,
      );
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final renderImages = tester.widgetList<RawImage>(find.byType(RawImage));
    expect(renderImages.length, 2);
    expect(renderImages.every((image) => image.image != null), isTrue);
    await tester.runAsync(() async {
      final image =
          await (key.currentContext!.findRenderObject()
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
      await Directory('artifacts/hand-orientation').create(recursive: true);
      await File('artifacts/hand-orientation/writing-marker-angle-review.png')
          .writeAsBytes(
            (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
                .asUint8List(),
          );
      image.dispose();
    });
  });
}
