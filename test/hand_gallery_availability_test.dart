import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/hand_settings/presentation/hand_picker/hand_gallery.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('imported custom hand remains selectable in $direction', (
      tester,
    ) async {
      int? selected;
      final image = base64Encode(
        File('assets/branding/mbsketch-symbol.png').readAsBytesSync(),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => selected = await showDialog<int>(
                  context: context,
                  builder: (_) => Directionality(
                    textDirection: direction,
                    child: HandGallery(selected: 0, customHand: image),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final card = find.ancestor(
        of: find.text('Custom'),
        matching: find.byType(InkWell),
      );
      expect(tester.widget<InkWell>(card).onTap, isNotNull);
      final semantics = find.ancestor(
        of: card,
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.enabled == true,
        ),
      );
      expect(semantics, findsOneWidget);
      await tester.ensureVisible(card);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(selected, 5);
      expect(find.byType(HandGallery), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
