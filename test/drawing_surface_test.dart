import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/sessions/drawing_cubit.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/widgets/drawing_toolbar.dart';

void main() {
  testWidgets(
    'resizing the canvas cancels a draft without committing displaced ink',
    (tester) async {
      final cubit = DrawingCubit()..choose(DrawingTool.line);
      var fit = 1.0;
      final committed = <DrawingStroke>[];
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (_, set) {
                update = set;
                return DrawingSurface(
                  cubit: cubit,
                  sceneId: 'scene',
                  boardSize: const Size(200, 100),
                  fit: fit,
                  enabled: true,
                  onStroke: committed.add,
                  child: const SizedBox(),
                );
              },
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(10, 20));
      await gesture.moveTo(const Offset(80, 30));
      await tester.pump();
      expect(cubit.state.points, isNotEmpty);
      update(() => fit = .5);
      await tester.pump();
      await tester.pump();
      await gesture.moveTo(const Offset(90, 40));
      await gesture.up();
      await tester.pump();
      expect(committed, isEmpty);
      expect(cubit.state.points, isEmpty);
      final next = await tester.startGesture(const Offset(10, 20));
      await next.moveTo(const Offset(60, 30));
      await next.up();
      await tester.pump();
      expect(committed, hasLength(1));
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    },
  );
  testWidgets(
    'preset selection and custom color apply/cancel retain style in RTL',
    (tester) async {
      final c = DrawingCubit()..choose(DrawingTool.line);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: DrawingToolbar(cubit: c)),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Doodle presets'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Double underline'));
      await tester.pumpAndSettle();
      expect(c.state.tool, DrawingTool.doubleUnderline);
      await tester.tap(find.byTooltip('Custom color'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '8647C9');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(c.state.style.color, 0xff8647c9);
      expect(c.recentColors.state.colors, [0xff8647c9]);
      expect(c.state.style.width, 4);
      expect(c.state.tool, DrawingTool.doubleUnderline);
      await tester.tap(find.byTooltip('Custom color'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '123');
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(find.text('Enter six HEX digits'), findsOneWidget);
      expect(c.state.style.color, 0xff8647c9);
      await tester.enterText(find.byType(TextField), 'FFFFFF');
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(c.state.style.color, 0xff8647c9);
      expect(c.recentColors.state.colors, [0xff8647c9]);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await c.close();
    },
  );
  testWidgets(
    'zoom-local drawing commits once, cancellation and select preserve canvas gestures',
    (tester) async {
      final cubit = DrawingCubit();
      final committed = <DrawingStroke>[];
      var baseTaps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: BlocBuilder<DrawingCubit, DrawingState>(
                bloc: cubit,
                buildWhen: (a, b) => a.enabled != b.enabled,
                builder: (_, s) => Transform.scale(
                  scale: 1.5,
                  child: SizedBox(
                    width: 300,
                    height: 200,
                    child: DrawingSurface(
                      cubit: cubit,
                      sceneId: 'a',
                      boardSize: const Size(600, 400),
                      fit: .5,
                      enabled: s.enabled,
                      onStroke: committed.add,
                      child: GestureDetector(
                        onTap: () => baseTaps++,
                        child: const ColoredBox(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final surface = find.byType(DrawingSurface);
      await tester.tap(surface);
      await tester.pump();
      expect(baseTaps, 1);
      cubit.choose(DrawingTool.freehand);
      await tester.pumpAndSettle();
      expect(tester.widget<DrawingSurface>(surface).enabled, isTrue);
      final box = tester.renderObject<RenderBox>(surface);
      final start = box.localToGlobal(const Offset(50, 60));
      final end = box.localToGlobal(const Offset(140, 90));
      final mouse = await tester.startGesture(
        start,
        kind: PointerDeviceKind.mouse,
      );
      expect(
        cubit.state.points,
        isNotEmpty,
        reason: "pointer down starts draft",
      );
      await mouse.moveTo(end);
      expect(
        cubit.state.points.length,
        greaterThan(1),
        reason: "move extends draft",
      );
      await tester.pump();
      expect(committed, isEmpty);
      expect(baseTaps, 1);
      await mouse.up();
      await tester.pump();
      expect(committed.length, 1);
      expect(
        (committed.single.points.first - const Offset(100, 120)).distance,
        lessThan(.0001),
      );
      expect(
        (committed.single.points.last - const Offset(280, 180)).distance,
        lessThan(.0001),
      );
      final cancelled = await tester.startGesture(start);
      await cancelled.moveTo(end);
      await cancelled.cancel();
      await tester.pump();
      expect(committed.length, 1);
      final escaped = await tester.startGesture(start);
      await escaped.moveTo(end);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await escaped.up();
      await tester.pump();
      expect(cubit.state.enabled, false);
      expect(committed.length, 1);
      await tester.tap(surface);
      await tester.pump();
      expect(baseTaps, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    },
  );
  testWidgets(
    'changing scenes discards unfinished strokes instead of carrying them back',
    (tester) async {
      final cubit = DrawingCubit()..choose(DrawingTool.line);
      final committed = <DrawingStroke>[];
      var scene = 'a';
      late StateSetter update;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return Center(
                child: DrawingSurface(
                  cubit: cubit,
                  sceneId: scene,
                  boardSize: const Size(300, 200),
                  fit: 1,
                  enabled: true,
                  onStroke: committed.add,
                  child: const ColoredBox(color: Colors.white),
                ),
              );
            },
          ),
        ),
      );
      final box = tester.renderObject<RenderBox>(find.byType(DrawingSurface));
      final gesture = await tester.startGesture(
        box.localToGlobal(const Offset(20, 20)),
      );
      await gesture.moveTo(box.localToGlobal(const Offset(100, 50)));
      expect(cubit.state.points.length, 2);
      update(() => scene = 'b');
      await tester.pumpAndSettle();
      await gesture.up();
      expect(committed, isEmpty);
      expect(cubit.state.points, isEmpty);
      update(() => scene = 'a');
      await tester.pumpAndSettle();
      expect(cubit.state.points, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await cubit.close();
    },
  );
  testWidgets(
    'drawing toolbar switches tools and retains width/color without document changes',
    (tester) async {
      final c = DrawingCubit();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: DrawingToolbar(cubit: c)),
        ),
      );
      await tester.tap(find.byTooltip('Freehand pen'));
      await tester.pumpAndSettle();
      expect(c.state.tool, DrawingTool.freehand);
      await tester.tap(find.byTooltip('Drawing color #d32f2f'));
      await tester.pumpAndSettle();
      expect(c.state.style.color, 0xffd32f2f);
      await tester.tap(find.byTooltip('Draw arrow'));
      await tester.pumpAndSettle();
      expect(c.state.tool, DrawingTool.arrow);
      expect(c.state.style.color, 0xffd32f2f);
      await tester.tap(find.byTooltip('Finish drawing'));
      await tester.pumpAndSettle();
      expect(c.state.enabled, false);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await c.close();
    },
  );
}
