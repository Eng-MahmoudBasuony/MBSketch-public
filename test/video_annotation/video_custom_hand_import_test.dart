import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/video_custom_hand_import.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'custom hand retains the PNG exactly and rejects invalid images',
    () async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(const ui.Rect.fromLTWH(0, 0, 8, 8), ui.Paint());
      final picture = recorder.endRecording();
      final image = await picture.toImage(8, 8);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      final bytes = data!.buffer.asUint8List();
      final encoded = await prepareVideoCustomHand(bytes);
      expect(base64Decode(encoded), bytes);
      await expectLater(
        prepareVideoCustomHand(Uint8List(0)),
        throwsFormatException,
      );
      await expectLater(
        prepareVideoCustomHand(
          Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
        ),
        throwsA(anything),
      );
    },
  );
}
