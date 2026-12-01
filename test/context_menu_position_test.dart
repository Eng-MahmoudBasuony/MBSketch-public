import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/context_menu_position.dart';

void main() {
  for (final direction in TextDirection.values) {
    testWidgets('pointer menu uses overlay edges in $direction', (
      tester,
    ) async {
      late BuildContext anchor;
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Builder(
                builder: (context) {
                  anchor = context;
                  return const SizedBox.expand();
                },
              ),
            ),
          ),
        ),
      );
      const point = Offset(120, 160);
      final position = contextMenuPosition(anchor, point);
      expect(position.left, 120);
      expect(position.top, 160);
      expect(position.right, 680);
      expect(position.bottom, 440);
      showMenu<void>(
        context: anchor,
        position: position,
        items: const [PopupMenuItem(child: Text('Action'))],
      );
      await tester.pumpAndSettle();
      final item = tester.getRect(find.byType(PopupMenuItem<void>));
      expect(item.left, closeTo(point.dx, 1));
      expect(item.top, inInclusiveRange(point.dy, point.dy + 16));
      expect(tester.takeException(), isNull);
    });
  }
}
