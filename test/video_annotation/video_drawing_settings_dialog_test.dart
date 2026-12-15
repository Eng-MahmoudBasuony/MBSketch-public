import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/drawing_settings/video_drawing_settings_dialog.dart';

import 'video_ink_plan_test.dart' as fixture;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('custom hand $direction stages import and applies one undo', (
      tester,
    ) async {
      final owner = VideoDocumentCubit(fixture.fixture());
      addTearDown(owner.close);
      final encoded = (await tester.runAsync(() async {
        final picture = ui.PictureRecorder();
        Canvas(picture).drawRect(
          const Rect.fromLTWH(0, 0, 8, 8),
          Paint()..color = Colors.blue,
        );
        final recorded = picture.endRecording();
        final image = await recorded.toImage(8, 8);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final encoded = base64Encode(bytes!.buffer.asUint8List());
        image.dispose();
        recorded.dispose();
        return encoded;
      }))!;
      var pending = Completer<String?>();
      await tester.pumpWidget(
        MaterialApp(
          builder: (_, child) =>
              Directionality(textDirection: direction, child: child!),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showVideoDrawingSettingsDialog(
                context,
                owner,
                importCustomHand: () => pending.future,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Import custom hand PNG'));
        await tester.pump();
      }

      await open();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
            .onPressed,
        isNull,
      );
      expect(owner.state.revision, 0);
      pending.complete(encoded);
      await tester.pumpAndSettle();
      expect(owner.state.revision, 0);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(owner.state.revision, 0);
      pending = Completer<String?>();
      await open();
      pending.complete(encoded);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Adjust imported hand'));
      await tester.pumpAndSettle();
      final xField = find.widgetWithText(TextFormField, 'Pen tip X (%)');
      await tester.enterText(xField, '20');
      await tester.pump();
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(owner.state.revision, 0);
      await tester.tap(find.text('Adjust imported hand'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextFormField>(xField).controller!.text, '0');
      await tester.enterText(xField, '150');
      await tester.pump();
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton).last).onPressed,
        isNull,
      );
      await tester.enterText(xField, '10');
      await tester.pump();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Pen tip Y (%)'),
        '50',
      );
      await tester.pump();
      tester.widget<Slider>(find.byType(Slider)).onChanged!(.3);
      await tester.pump();
      await tester.tap(find.text('Apply').last);
      await tester.pumpAndSettle();
      expect(owner.state.revision, 0);
      await tester.tap(find.text('Apply').last);
      await tester.pumpAndSettle();
      expect(owner.state.revision, 1);
      expect(owner.state.document.drawingSettings.customHandPlacement.tipX, .1);
      expect(owner.state.document.drawingSettings.customHandPlacement.tipY, .5);
      expect(
        owner.state.document.drawingSettings.customHandPlacement.scale,
        .3,
      );
      expect(owner.state.document.drawingSettings.hand, 5);
      expect(owner.state.document.drawingSettings.customHand, encoded);
      owner.undo();
      expect(
        owner.state.document.drawingSettings.hand,
        fixture.fixture().drawingSettings.hand,
      );
      owner.redo();
      expect(owner.state.document.drawingSettings.customHand, encoded);
    });
  }
}
