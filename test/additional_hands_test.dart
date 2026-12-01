import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/drawing_hands.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'new hands persist and their pen tips meet the same drawing point',
    () async {
      final store = ArtworkStore();
      await store.loadHands();
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      for (var i = 0; i < additionalHands.length; i++) {
        final hand = additionalHands[i];
        final settings = ProjectSettings(hand: i + 6);
        expect(ProjectSettings.fromJson(settings.toJson()).hand, i + 6);
        final point = ui.Offset((i % 3) * 500 + 100, (i ~/ 3) * 400 + 200);
        final dimensions = store.handSizes[i + 6]!;
        final rect = hand.placement(point, displaySize: dimensions);
        expect(
          (rect.topLeft +
                  ui.Offset(
                    hand.tip.dx * dimensions.width / hand.sourceSize.width,
                    hand.tip.dy * dimensions.height / hand.sourceSize.height,
                  ) -
                  point)
              .distance,
          lessThan(1e-9),
        );
        canvas.drawRect(
          ui.Rect.fromLTWH((i % 3) * 500.0, (i ~/ 3) * 400.0, 500, 400),
          ui.Paint()
            ..color = i.isEven
                ? const ui.Color(0xffffffff)
                : const ui.Color(0xff252530),
        );
        canvas.drawLine(
          point - const ui.Offset(60, 0),
          point,
          ui.Paint()
            ..color = const ui.Color(0xffff0000)
            ..strokeWidth = 2,
        );
        final image = store.hands[i + 6]!;
        canvas.drawImageRect(
          image,
          ui.Rect.fromLTWH(
            0,
            0,
            image.width.toDouble(),
            image.height.toDouble(),
          ),
          rect,
          ui.Paint(),
        );
      }
      final picture = recorder.endRecording();
      final image = await picture.toImage(
        1500,
        ((additionalHands.length + 2) ~/ 3) * 400,
      );
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await Directory('artifacts').create(recursive: true);
      await File('artifacts/hand-placement-review.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
      picture.dispose();
      store.dispose();
    },
  );
}
