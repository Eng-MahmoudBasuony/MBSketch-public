import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/geometry_editor/video_geometry_dialog.dart';
import 'package:mbsketch/features/design_system/presentation/fields/numeric_field.dart';

import 'video_ink_plan_test.dart' as fixture;

void main() {
  for (final direction in TextDirection.values) {
    testWidgets(
      'geometry dialog $direction validates buffers, cancels, merges rapid intents and applies once',
      (tester) async {
        final owner = VideoDocumentCubit(fixture.fixture());
        addTearDown(owner.close);
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) =>
                Directionality(textDirection: direction, child: child!),
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => showVideoGeometryDialog(
                  context,
                  owner: owner,
                  annotation: owner.state.document.annotations.single,
                ),
                child: const Text('open'),
              ),
            ),
          ),
        );
        Finder input(String label) => find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is NumericField && w.label == label,
          ),
          matching: find.byType(TextField),
        );
        Future<void> open() async {
          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();
        }

        await open();
        await tester.enterText(input('Width'), '0');
        await tester.pump();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNull,
        );
        expect(owner.state.revision, 0);
        await tester.enterText(input('Width'), '240');
        await tester.pump();
        expect(
          tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
          isNotNull,
        );
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(owner.state.revision, 0);
        final original = owner.state.document.annotations.single;
        await open();
        await tester.enterText(input('X'), '35');
        await tester.enterText(input('Y'), '80');
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();
        expect(owner.state.revision, 1);
        final changed = owner.state.document.annotations.single;
        expect(changed.graphic.x, 35);
        expect(changed.graphic.y, 80);
        expect(changed.timing, same(original.timing));
        expect(changed.targetId, original.targetId);
        expect(changed.graphic.svg, original.graphic.svg);
        owner.undo();
        expect(owner.state.document.annotations.single, same(original));
        expect(tester.takeException(), isNull);
      },
    );
  }
}
