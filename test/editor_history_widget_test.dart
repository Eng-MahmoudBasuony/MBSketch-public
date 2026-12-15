import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });
  for (final config in [
    (locale: 'en', width: 1360.0),
    (locale: 'ar', width: 800.0),
  ]) {
    testWidgets(
      'pointer cancellation keeps one bounded undo step ${config.locale}',
      (tester) async {
        rootBundle.clear();
        final previous = SharedPreferencesAsyncPlatform.instance;
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = previous;
        });
        tester.view.physicalSize = Size(config.width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final graphic = Graphic(
          id: 'moving',
          x: 300,
          y: 220,
          width: 120,
          height: 90,
          duration: 3,
          svg: '<svg width="120" height="90"><rect x="2" y="2" width="116" height="86" fill="white" stroke="black"/></svg>',
        );
        final project = DoodleProject(
          title: 'History pointer fixture',
          scenes: [
            Scene(graphics: [graphic]),
          ],
        );
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'opendoodler.recent': jsonEncode([project.toJson()]),
              'mbsketch.language': config.locale,
            });
        await tester.pumpWidget(const MBSketchApp());
        Future<void> settle() async {
          await (() async {
            for (var i = 0; i < 10; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 30)),
              );
              await tester.pump();
            }
          })();
          await tester.pumpAndSettle();
        }

        await (() async {
          for (
            var i = 0;
            i < 100 && find.text(project.title).evaluate().isEmpty;
            i++
          ) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 30)),
            );
            await tester.pump(const Duration(milliseconds: 50));
          }
        })();
        await tester.ensureVisible(find.text(project.title));
        await tester.pumpAndSettle();
        await tester.tap(find.text(project.title));
        await settle();
        final editor = tester
            .widgetList<BlocBuilder<EditorCubit, EditorState>>(
              find.byWidgetPredicate(
                (w) => w is BlocBuilder<EditorCubit, EditorState>,
              ),
            )
            .single
            .bloc!;
        editor.select('moving');
        for (var i = 0; i < 99; i++) {
          editor.change(editor.state.project.copyWith(title: 'edit-$i'));
        }
        await settle();
        Offset center() {
          final surface = find.byType(DrawingSurface);
          final fit = tester.widget<DrawingSurface>(surface).fit;
          return (tester.renderObject(surface) as RenderBox).localToGlobal(
            editor.state.scene.graphics.single.rect.center * fit,
          );
        }

        final before = editor.state.project;
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        final cancelled = await tester.startGesture(
          center(),
          kind: PointerDeviceKind.mouse,
        );
        await cancelled.moveBy(const Offset(35, 20));
        await cancelled.moveBy(const Offset(8, 3));
        await cancelled.cancel();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle();
        final afterCancel = editor.state.project;
        expect(
          afterCancel.scenes.first.graphics.single.rect,
          isNot(before.scenes.first.graphics.single.rect),
        );
        editor.undo();
        expect(editor.state.project, same(before));
        editor.redo();
        expect(editor.state.project, same(afterCancel));
        await settle();
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        final ended = await tester.startGesture(
          center(),
          kind: PointerDeviceKind.mouse,
        );
        await ended.moveBy(const Offset(35, 20));
        await ended.moveBy(const Offset(8, 3));
        await ended.up();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle();
        final tip = editor.state.project;
        editor.undo();
        expect(editor.state.project, same(afterCancel));
        editor.redo();
        expect(editor.state.project, same(tip));
        var steps = 0;
        while (editor.canUndo) {
          editor.undo();
          steps++;
        }
        expect(steps, 100);
        expect(editor.state.project.id, project.id);
        expect(editor.state.scene.graphics.single.id, graphic.id);
        expect(editor.state.scene.graphics.single.duration, graphic.duration);
        expect(tester.takeException(), isNull);
        await settle();
      },
    );
  }
}
