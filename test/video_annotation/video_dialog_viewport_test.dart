import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/presentation/widgets/video_dialog_viewport.dart';

void main() {
  for (final aspect in [16 / 9, 1182 / 960, 9 / 16]) {
    testWidgets('viewport reserves actions and keeps aspect $aspect', (
      tester,
    ) async {
      const childKey = ValueKey('fitted-video');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                VideoDialogViewport(
                  aspectRatio: aspect,
                  child: const SizedBox(key: childKey),
                ),
                const Text('Review controls'),
              ],
            ),
          ),
        ),
      );
      final box = tester.getSize(find.byKey(childKey));
      expect(box.width / box.height, closeTo(aspect, .000001));
      expect(
        box.height,
        lessThanOrEqualTo(600 * VideoDialogViewport.availableHeightFraction),
      );
      expect(
        tester.getBottomRight(find.text('Review controls')).dy,
        lessThan(600),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
