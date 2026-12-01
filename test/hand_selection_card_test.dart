import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/widgets/hand_selection_card.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('hand card fits and opens gallery in $direction', (
      tester,
    ) async {
      var opened = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Directionality(
              textDirection: direction,
              child: SizedBox(
                width: 280,
                child: HandSelectionCard(hand: 0, onTap: () => opened = true),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Light Skin'), findsOneWidget);
      await tester.tap(find.text('Light Skin'));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }
}
