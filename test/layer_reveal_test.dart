import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/layer_reveal_intent.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/revealable_layer_list.dart';

void main() {
  test(
    'active member is independent of selected group; context validation',
    () {
      final intent = LayerRevealIntent();
      addTearDown(intent.dispose);
      intent.select('scene', 'member-b', LayerSelectionSource.canvas);
      intent.validate(
        'scene',
        {'member-a', 'member-b'},
        ['member-a', 'member-b'],
      );
      expect(intent.target!.graphicId, 'member-b');
      final revision = intent.revision;
      intent.select('scene', 'member-b', LayerSelectionSource.canvas);
      expect(intent.revision, revision + 1);
      intent.validate('next-scene', {'member-b'}, ['member-b']);
      expect(intent.target, isNull);
      intent.select('scene', 'deleted', LayerSelectionSource.canvas);
      intent.validate('scene', {'deleted'}, ['other']);
      expect(intent.target, isNull);
    },
  );

  Future<void> mount(
    WidgetTester tester,
    LayerRevealIntent intent, {
    bool visible = true,
    bool reduced = false,
    String scene = 'scene',
    double scale = 1,
    TextDirection direction = TextDirection.ltr,
    double Function(int)? bodyHeight,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            disableAnimations: reduced,
            textScaler: TextScaler.linear(scale),
          ),
          child: Directionality(
            textDirection: direction,
            child: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 300,
                  height: 320,
                  child: RevealableLayerList(
                    sceneId: scene,
                    visible: visible,
                    ids: [for (var i = 0; i < 300; i++) '$i'],
                    intent: intent,
                    onReorderItem: (_, _) {},
                    itemBuilder: (context, index, anchor) => Card(
                      key: ValueKey('card-$index'),
                      child: Column(
                        children: [
                          SizedBox(
                            key: anchor,
                            height: 110 + index % 4 * 17,
                            child: ReorderableDragStartListener(
                              index: index,
                              child: Text('Header $index عنصر'),
                            ),
                          ),
                          SizedBox(
                            height:
                                bodyHeight?.call(index) ??
                                (index % 7 == 0 ? 440 : 40 + index % 5 * 18),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  ScrollController controller(WidgetTester tester) => tester
      .widget<ReorderableListView>(find.byType(ReorderableListView))
      .scrollController!;
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 160; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(tester.takeException(), isNull);
  }

  void visibleHeader(WidgetTester tester, int index) {
    final list = tester.getRect(find.byType(ReorderableListView));
    final header = tester.getRect(find.text('Header $index عنصر'));
    expect(header.top, greaterThanOrEqualTo(list.top - 1));
    expect(
      header.top + 110 + index % 4 * 17,
      lessThanOrEqualTo(list.bottom + 1),
    );
  }

  for (final reduced in [false, true]) {
    testWidgets('distant variable-height last middle first reduced=$reduced', (
      tester,
    ) async {
      final intent = LayerRevealIntent();
      addTearDown(intent.dispose);
      await mount(tester, intent, reduced: reduced);
      for (final index in [299, 140, 0]) {
        intent.select('scene', '$index', LayerSelectionSource.canvas);
        await settle(tester);
        visibleHeader(tester, index);
      }
    });
  }

  testWidgets('clustered tall rows and huge row still reach exact target', (
    tester,
  ) async {
    final intent = LayerRevealIntent();
    addTearDown(intent.dispose);
    await mount(
      tester,
      intent,
      reduced: true,
      bodyHeight: (i) => i == 149
          ? 10000
          : i < 150
          ? 600
          : 5,
    );
    for (final index in [250, 100, 299, 149, 0]) {
      intent.select('scene', '$index', LayerSelectionSource.canvas);
      await settle(tester);
      visibleHeader(tester, index);
    }
  });

  testWidgets('same ID layer to canvas changes source and resumes navigation', (
    tester,
  ) async {
    final intent = LayerRevealIntent();
    addTearDown(intent.dispose);
    await mount(tester, intent);
    intent.select('scene', '299', LayerSelectionSource.layer);
    await settle(tester);
    expect(controller(tester).offset, 0);
    intent.select('scene', '299', LayerSelectionSource.canvas);
    await settle(tester);
    visibleHeader(tester, 299);
  });

  testWidgets(
    'already visible and property updates do not move; no focus transfer',
    (tester) async {
      final intent = LayerRevealIntent();
      addTearDown(intent.dispose);
      await mount(tester, intent);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      final beforeFocus = FocusManager.instance.primaryFocus;
      final before = controller(tester).offset;
      intent.select('scene', '0', LayerSelectionSource.canvas);
      await settle(tester);
      expect(controller(tester).offset, before);
      expect(FocusManager.instance.primaryFocus, same(beforeFocus));
      await mount(tester, intent);
      await settle(tester);
      expect(controller(tester).offset, before);
    },
  );

  testWidgets(
    'latest target wins; pointer scroll cancels without deferred restart',
    (tester) async {
      final intent = LayerRevealIntent();
      addTearDown(intent.dispose);
      await mount(tester, intent);
      intent.select('scene', '299', LayerSelectionSource.canvas);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      intent.select('scene', '0', LayerSelectionSource.canvas);
      await settle(tester);
      visibleHeader(tester, 0);
      intent.select('scene', '250', LayerSelectionSource.canvas);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 32));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(ReorderableListView)),
      );
      await gesture.moveBy(const Offset(0, -30));
      await gesture.up();
      await settle(tester);
      final stopped = controller(tester).offset;
      await mount(tester, intent);
      await settle(tester);
      expect(controller(tester).offset, stopped);
      intent.select('scene', '250', LayerSelectionSource.canvas);
      await settle(tester);
      visibleHeader(tester, 250);
    },
  );

  testWidgets('gesture and closed tools defer; scene switch cancels', (
    tester,
  ) async {
    final intent = LayerRevealIntent();
    addTearDown(intent.dispose);
    await mount(tester, intent, visible: false);
    intent.select('scene', '299', LayerSelectionSource.canvas);
    await settle(tester);
    expect(controller(tester).offset, 0);
    intent.gesture(true);
    await mount(tester, intent);
    await settle(tester);
    expect(controller(tester).offset, 0);
    intent.gesture(false);
    await settle(tester);
    visibleHeader(tester, 299);
    intent.select('scene', '0', LayerSelectionSource.canvas);
    await tester.pump();
    await mount(tester, intent, scene: 'other');
    await settle(tester);
    expect(intent.target!.sceneId, 'scene');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'layer click source does not auto scroll and keyboard is usable',
    (tester) async {
      final intent = LayerRevealIntent();
      addTearDown(intent.dispose);
      await mount(tester, intent, direction: TextDirection.rtl, scale: 1.5);
      intent.select('scene', '299', LayerSelectionSource.layer);
      await settle(tester);
      expect(controller(tester).offset, 0);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      expect(tester.takeException(), isNull);
    },
  );
  for (final cancel in [false, true]) {
    testWidgets(
      'reorder proxy defers through drop or cancel=$cancel and releases',
      (tester) async {
        final intent = LayerRevealIntent();
        addTearDown(intent.dispose);
        await mount(tester, intent, bodyHeight: (_) => 40);
        final drag = await tester.startGesture(
          tester.getCenter(find.text('Header 0 عنصر')),
        );
        await drag.moveBy(const Offset(0, 20));
        await tester.pump();
        final proxy = find.byWidgetPredicate(
          (w) => w is TooltipVisibility && !w.visible,
        );
        expect(proxy, findsOneWidget);
        intent.select('scene', '299', LayerSelectionSource.canvas);
        await tester.pump(const Duration(milliseconds: 32));
        expect(controller(tester).offset, 0);
        if (cancel) {
          await drag.cancel();
        } else {
          await drag.up();
        }
        for (var i = 0; i < 80 && proxy.evaluate().isNotEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          if (proxy.evaluate().isNotEmpty) expect(controller(tester).offset, 0);
        }
        expect(proxy, findsNothing);
        await settle(tester);
        visibleHeader(tester, 299);
      },
    );
  }
}
