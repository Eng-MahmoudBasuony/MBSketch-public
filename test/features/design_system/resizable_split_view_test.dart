import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/panels/resizable_split_view.dart';

const _divider = ValueKey('test-divider');
const _bottom = ValueKey('test-bottom');

class _SplitHarness extends StatefulWidget {
  const _SplitHarness({super.key, this.direction = TextDirection.ltr});
  final TextDirection direction;

  @override
  State<_SplitHarness> createState() => _SplitHarnessState();
}

class _SplitHarnessState extends State<_SplitHarness> {
  double extent = 300;
  final changes = <double>[];
  int completions = 0;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Directionality(
        textDirection: widget.direction,
        child: ResizableSplitView(
          top: const _Pane(),
          bottom: const SizedBox.expand(key: _bottom),
          bottomExtent: extent,
          minBottomExtent: 220,
          maxBottomExtent: 500,
          onExtentChanged: (value) => setState(() {
            extent = value;
            changes.add(value);
          }),
          onResizeEnd: () => completions++,
          resizeLabel: 'Resize panel',
          resizeHint: 'Resize with pointer or arrow keys',
          dividerKey: _divider,
        ),
      ),
    ),
  );
}

class _Pane extends StatefulWidget {
  const _Pane();

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> {
  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  test(
    'controlled split rejects invalid geometry and accepts clamped extents',
    () {
      ResizableSplitView split({
        double extent = 300,
        double min = 220,
        double max = 500,
      }) => ResizableSplitView(
        top: const SizedBox(),
        bottom: const SizedBox(),
        bottomExtent: extent,
        minBottomExtent: min,
        maxBottomExtent: max,
        onExtentChanged: (_) {},
        onResizeEnd: () {},
        resizeLabel: 'Resize panel',
        resizeHint: 'Resize hint',
      );
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(() => split(extent: value), throwsAssertionError);
        expect(() => split(min: value), throwsAssertionError);
        expect(() => split(max: value), throwsAssertionError);
      }
      expect(() => split(min: -1), throwsAssertionError);
      expect(() => split(min: 500, max: 220), throwsAssertionError);
      expect(() => split(extent: 900), returnsNormally);
      expect(() => split(extent: -10), returnsNormally);
    },
  );

  testWidgets('drag clamps extent and keeps the composed pane mounted', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final key = GlobalKey<_SplitHarnessState>();
    await tester.pumpWidget(_SplitHarness(key: key));
    final pane = tester.state(find.byType(_Pane));
    final divider = find.byKey(_divider);
    expect(tester.getSize(divider).height, 18);
    final drag = await tester.startGesture(tester.getCenter(divider));
    await drag.moveBy(const Offset(0, -30));
    await tester.pump();
    // Measure after recognition so pointer slop is not mistaken for resizing.
    final beforeMove = key.currentState!.extent;
    await drag.moveBy(const Offset(0, -70));
    await drag.up();
    await tester.pump();
    expect(key.currentState!.extent, beforeMove + 70);
    expect(tester.getSize(find.byKey(_bottom)).height, beforeMove + 70);
    expect(key.currentState!.completions, 1);
    expect(tester.state(find.byType(_Pane)), same(pane));
    await tester.drag(divider, const Offset(0, -500));
    await tester.pump();
    expect(key.currentState!.extent, 500);
    await tester.drag(divider, const Offset(0, 600));
    await tester.pump();
    expect(key.currentState!.extent, 220);
    expect(key.currentState!.changes, everyElement(inInclusiveRange(220, 500)));
    expect(tester.state(find.byType(_Pane)), same(pane));
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('focused keyboard repeats step once and key up stays inert', (
    tester,
  ) async {
    final key = GlobalKey<_SplitHarnessState>();
    await tester.pumpWidget(_SplitHarness(key: key));
    await tester.tap(find.byKey(_divider));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(key.currentState!.extent, 324);
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(key.currentState!.extent, 348);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(key.currentState!.extent, 348);
    expect(key.currentState!.completions, 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(key.currentState!.extent, 324);
    expect(key.currentState!.completions, 3);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  for (final direction in TextDirection.values) {
    testWidgets(
      'accessible slider actions preserve vertical meaning $direction',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          final key = GlobalKey<_SplitHarnessState>();
          await tester.pumpWidget(
            _SplitHarness(key: key, direction: direction),
          );
          final node = tester.getSemantics(
            find.bySemanticsLabel('Resize panel'),
          );
          expect(node.flagsCollection.isSlider, isTrue);
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.increase),
            isTrue,
          );
          expect(
            node.getSemanticsData().hasAction(SemanticsAction.decrease),
            isTrue,
          );
          node.owner!.performAction(node.id, SemanticsAction.increase);
          await tester.pump();
          expect(key.currentState!.extent, 324);
          node.owner!.performAction(node.id, SemanticsAction.decrease);
          await tester.pump();
          expect(key.currentState!.extent, 300);
          expect(key.currentState!.completions, 2);
          expect(
            find.byTooltip('Resize with pointer or arrow keys'),
            findsOneWidget,
          );
          await tester.pumpWidget(const SizedBox());
          expect(tester.takeException(), isNull);
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}
