import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/audio_file_reader.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/features/video_annotation/application/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/audio_editor/video_audio_dialog.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

import 'video_audio_plan_test.dart' as fixture;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'video audio $direction validates position, cancels and commits one gain edit',
      (tester) async {
        final original = fixture.fixture();
        final owner = VideoDocumentCubit(original);
        addTearDown(owner.close);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) =>
                Directionality(textDirection: direction, child: child!),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showVideoAudioDialog(
                  context,
                  owner: owner,
                  reader: AudioFileReader(WaveformRepository()),
                  pickAudio: () async => null,
                  insertionTime: Duration.zero,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        Future<void> open() async {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
        }

        await open();
        final field = find.descendant(
          of: find
              .byWidgetPredicate(
                (w) =>
                    w is NumericField && w.label == 'Audio position (seconds)',
              )
              .first,
          matching: find.byType(TextField),
        );
        await tester.ensureVisible(field);
        await tester.enterText(field, '1e308');
        await tester.pump();
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Apply'))
              .onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(owner.state.document, same(original));
        await open();
        await tester.tap(find.text('Add audio'));
        await tester.pumpAndSettle();
        expect(find.text('Unable to import audio.'), findsNothing);
        tester.widget<Slider>(find.byType(Slider).first).onChanged!(.3);
        await tester.pump();
        expect(owner.state.document, same(original));
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(owner.state.revision, 1);
        expect(owner.state.document.originalAudioVolume, .3);
        expect(owner.state.document.audio, original.audio);
        owner.undo();
        expect(owner.state.document, same(original));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
