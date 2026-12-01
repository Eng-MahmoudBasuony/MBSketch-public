import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/widgets/custom_hand_alignment.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'calibration uses image coordinates and draft intent in $direction',
      (tester) async {
        final encoded = (await tester.runAsync(() async {
          final recorder = ui.PictureRecorder();
          Canvas(recorder).drawRect(
            const Rect.fromLTWH(0, 0, 40, 20),
            Paint()..color = Colors.blue,
          );
          final picture = recorder.endRecording();
          final image = await picture.toImage(40, 20);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          image.dispose();
          picture.dispose();
          return base64Encode(bytes!.buffer.asUint8List());
        }))!;
        var value = CustomHandPlacement.legacy;
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: SizedBox(
                  width: 400,
                  child: StatefulBuilder(
                    builder: (context, setState) => CustomHandAlignment(
                      encodedImage: encoded,
                      value: value,
                      onChanged: (next) => setState(() => value = next),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pumpAndSettle();
        final imageRect = tester.getRect(find.byType(Image));
        await tester.tapAt(
          imageRect.topLeft +
              Offset(imageRect.width * .25, imageRect.height * .75),
        );
        await tester.pump();
        expect(value.tipX, closeTo(.25, 1e-6));
        expect(value.tipY, closeTo(.75, 1e-6));
        expect(value.scale, 1);
        await tester.tap(find.text('Reset hand alignment'));
        await tester.pump();
        expect(value, CustomHandPlacement.legacy);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
