import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/widgets/drawing_order_controls.dart';
import 'package:mbsketch/features/drawing_order/presentation/order_editor/widgets/drawing_order_overlay.dart';

void main() {
  DrawingOrderControls controls({
    bool active = true,
    bool busy = false,
    bool previewing = false,
    bool canUndo = true,
    bool canSelect = true,
    VoidCallback? onApply,
    VoidCallback? onCancel,
  }) => DrawingOrderControls(
    active: active,
    canStartSelection: canSelect,
    canUndo: canUndo,
    remainingCount: 3,
    selectionOnly: false,
    previewBusy: busy,
    previewing: previewing,
    onStartScene: () {},
    onStartSelection: () {},
    onUndo: () {},
    onReset: () {},
    onPreview: () {},
    onCancel: onCancel ?? () {},
    onApply: onApply ?? () {},
  );

  testWidgets(
    'actions reflect eligibility and cancel remains usable while busy',
    (tester) async {
      var cancelled = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: controls(busy: true, onCancel: () => cancelled++),
          ),
        ),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      for (final button in tester.widgetList<OutlinedButton>(
        find.byType(OutlinedButton),
      )) {
        expect(button.onPressed, isNull);
      }
      await tester.tap(find.text('Cancel'));
      expect(cancelled, 1);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: controls(active: false, canSelect: false)),
        ),
      );
      final starters = tester
          .widgetList<OutlinedButton>(find.byType(OutlinedButton))
          .toList();
      expect(starters.first.onPressed, isNotNull);
      expect(starters.last.onPressed, isNull);
    },
  );

  testWidgets('preview action reports the running plan without owning it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: controls(previewing: true))),
    );
    expect(find.text('Stop preview'), findsOneWidget);
    expect(find.byIcon(Icons.stop), findsOneWidget);
    expect(find.text('Preview'), findsNothing);
  });

  testWidgets(
    'native buttons support keyboard without document or focus ownership',
    (tester) async {
      var applied = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: controls(onApply: () => applied++)),
        ),
      );
      Focus.of(tester.element(find.text('Apply'))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(applied, 1);
    },
  );

  testWidgets(
    'controls reflow at narrow widths and text scaling without overflow',
    (tester) async {
      for (final direction in TextDirection.values) {
        for (final brightness in Brightness.values) {
          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brightness),
              home: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: Directionality(
                  textDirection: direction,
                  child: Scaffold(
                    body: SingleChildScrollView(
                      child: SizedBox(width: 280, child: controls()),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.text('Remaining elements: 3'), findsOneWidget);
        }
      }
    },
  );

  testWidgets(
    'badges display projected order, remain editor-only and pass through taps',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 200,
              height: 200,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      onTap: () => taps++,
                      child: const ColoredBox(color: Colors.white),
                    ),
                  ),
                  const Positioned.fill(
                    child: DrawingOrderOverlay(
                      badges: [
                        DrawingOrderBadge(
                          graphicId: 'graphic',
                          name: 'Arabic / English',
                          order: 2,
                          anchor: Offset(20, 30),
                          chosen: true,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      expect(find.text('2'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Drawing order 2: Arabic / English'),
        findsOneWidget,
      );
      final badgeRect = tester.getRect(find.byType(DecoratedBox));
      expect(badgeRect.topLeft, const Offset(20, 30));
      await tester.tapAt(tester.getCenter(find.text('2')));
      expect(taps, 1);
      expect(find.byType(TextField), findsNothing);
    },
  );
  testWidgets(
    'badge edges use measured size at large text scale and long order',
    (tester) async {
      for (final anchor in [const Offset(120, 90), const Offset(-30, -20)]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: SizedBox(
                  width: 120,
                  height: 90,
                  child: DrawingOrderOverlay(
                    badges: [
                      DrawingOrderBadge(
                        graphicId: 'edge',
                        name: 'عنصر',
                        order: 123456,
                        anchor: anchor,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final rect = tester.getRect(find.byType(DecoratedBox));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(120));
        expect(rect.bottom, lessThanOrEqualTo(90));
        if (anchor.dx > 0) {
          expect(rect.right, 120);
          expect(rect.bottom, 90);
        } else {
          expect(rect.topLeft, Offset.zero);
        }
        expect(tester.takeException(), isNull);
      }
    },
  );
}
