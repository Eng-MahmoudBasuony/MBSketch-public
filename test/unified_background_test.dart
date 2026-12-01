import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/board_background_painter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'one background choice controls rendered color independently of board',
    () async {
      for (final entry in {
        BoardBackground.board: 0xffffffff,
        BoardBackground.black: 0xff222222,
        BoardBackground.green: 0xff006400,
      }.entries) {
        final recorder = ui.PictureRecorder();
        BoardBackgroundPainter.paint(
          ui.Canvas(recorder),
          const ui.Size(10, 10),
          ProjectSettings(board: 2, boardBackground: entry.key),
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(10, 10);
        try {
          final data = (await image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          expect(data.getUint8(0), (entry.value >> 16) & 255);
          expect(data.getUint8(1), (entry.value >> 8) & 255);
          expect(data.getUint8(2), entry.value & 255);
          expect(data.getUint8(3), 255);
        } finally {
          image.dispose();
          picture.dispose();
        }
      }
    },
  );
}
