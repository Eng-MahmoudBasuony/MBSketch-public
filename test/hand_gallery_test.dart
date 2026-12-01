import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/hand_gallery.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('hand gallery selects and cancels in $direction', (
      tester,
    ) async {
      int? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<int>(
                    context: context,
                    builder: (_) => Directionality(
                      textDirection: direction,
                      child: const HandGallery(selected: 0),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byType(Image), findsNWidgets(13));
      expect(find.text('Import a PNG in project settings'), findsOneWidget);
      final cards = tester
          .widgetList<InkWell>(
            find.descendant(
              of: find.byType(Wrap),
              matching: find.byType(InkWell),
            ),
          )
          .toList();
      expect(cards.length, HandGallery.labels.length);
      expect(
        HandGallery.displayOrder.toSet(),
        Set<int>.from(List.generate(HandGallery.labels.length, (i) => i)),
      );
      for (var i = 0; i < cards.length; i++) {
        expect(
          find.descendant(
            of: find.byWidget(cards[i]),
            matching: find.text(
              HandGallery.labels[HandGallery.displayOrder[i]],
            ),
          ),
          findsOneWidget,
        );
      }
      final firstCard = find.byWidget(cards[0]);
      final secondCard = find.byWidget(cards[1]);
      expect(
        find.descendant(
          of: firstCard,
          matching: find.text('Wheat skin black fineliner'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: secondCard,
          matching: find.text('Wheat skin black pencil'),
        ),
        findsOneWidget,
      );
      final customCard = cards[HandGallery.displayOrder.indexOf(5)];
      expect(customCard.onTap, isNull);
      final customSemantics = find.ancestor(
        of: find.byWidget(customCard),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.enabled == false,
        ),
      );
      expect(customSemantics, findsOneWidget);
      await tester.ensureVisible(find.text('Custom'));
      await tester.tap(find.text('Custom'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(find.byType(HandGallery), findsOneWidget);
      for (final choice in {'None': 4}.entries) {
        await tester.ensureVisible(find.text(choice.key));
        await tester.tap(find.text(choice.key));
        await tester.pumpAndSettle();
        expect(result, choice.value);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
      }
      await tester.ensureVisible(find.text('Cartoon'));
      await tester.tap(find.text('Cartoon'));
      await tester.pumpAndSettle();
      expect(result, 2);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Wheat skin ink pen'));
      await tester.tap(find.text('Wheat skin ink pen'));
      await tester.pumpAndSettle();
      expect(result, 12);
      for (final choice in {
        'Wheat skin black pencil': 13,
        'Wheat skin black fineliner': 14,
      }.entries) {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(choice.key));
        await tester.ensureVisible(find.text(choice.key));
        await tester.tap(find.text(choice.key));
        await tester.pumpAndSettle();
        expect(result, choice.value);
      }

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(result, isNull);
      expect(tester.takeException(), isNull);
    });
  }
}
