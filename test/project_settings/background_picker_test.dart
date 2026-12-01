import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_settings/presentation/project_settings/widgets/background_picker.dart';

void main() {
  for (final style in BackgroundTileStyle.values) {
    testWidgets('background $style retains choices, painting and selection', (
      tester,
    ) async {
      var selected = BoardBackground.board;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: TextDirection.rtl,
              child: StatefulBuilder(
                builder: (context, setState) => BackgroundPicker(
                  settings: ProjectSettings(boardBackground: selected),
                  tileStyle: style,
                  textDirection: TextDirection.ltr,
                  onChanged: (value) => setState(() => selected = value),
                ),
              ),
            ),
          ),
        ),
      );
      expect(
        find.byType(InkWell),
        findsNWidgets(BoardBackground.values.length),
      );
      final paint = find
          .descendant(
            of: find.byType(BackgroundPicker),
            matching: find.byType(CustomPaint),
          )
          .first;
      expect(tester.getSize(paint).height, 42);
      expect(tester.getSize(find.byType(InkWell).first).width, 96);
      final check = find.byIcon(Icons.check_rounded);
      expect(
        tester.getCenter(check).dx,
        greaterThan(tester.getCenter(paint).dx),
      );
      await tester.tap(find.text(BoardBackground.cream.label));
      await tester.pump();
      expect(selected, BoardBackground.cream);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
