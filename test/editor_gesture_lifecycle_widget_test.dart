import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/drawing/presentation/drawing_canvas/drawing_surface.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';

import 'support/gesture_project_fixture.dart';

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
    for (final action in ['new', 'open-end', 'open-cancel']) {
      testWidgets('project lifecycle UI $action ${config.locale}', (
        tester,
      ) async {
        final (:editor, :pendingFile, :settle) = await openGestureFixture(
          tester,
          config,
        );
        Offset center() {
          final surface = find.byType(DrawingSurface);
          final fit = tester.widget<DrawingSurface>(surface).fit;
          return (tester.renderObject(surface) as RenderBox).localToGlobal(
            editor.state.scene.graphics.single.rect.center * fit,
          );
        }

        final before = editor.state.project;
        final dynamic window = tester.state(find.byType(EditorWindow));
        if (action != 'new') {
          final commands =
              window.nativeCommands(editor.state) as Map<String, VoidCallback?>;
          expect(commands['Open Project'], isNotNull);
          commands['Open Project']!();
          await settle();
          expect(pendingFile.started.isCompleted, isTrue);
        }

        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        final held = await tester.startGesture(
          center(),
          pointer: 7,
          kind: PointerDeviceKind.mouse,
        );
        await held.moveBy(const Offset(35, 20));
        await held.moveBy(const Offset(8, 3));
        await settle();
        expect(
          editor.state.scene.graphics.single.rect,
          isNot(before.scenes.first.graphics.single.rect),
        );
        if (action != 'new') {
          final moved = editor.state.project;
          pendingFile.bytes.complete(
            Uint8List.fromList(
              utf8.encode(DoodleProject(title: 'Replacement QA').encode()),
            ),
          );
          await settle();

          expect(
            editor.state.project,
            same(moved),
            reason: 'A late file read must preserve edits made while opening.',
          );
        }
        final command = action == 'new' ? 'New Project' : 'Open Project';
        final commands =
            window.nativeCommands(editor.state) as Map<String, VoidCallback?>;
        expect(commands[command], isNotNull);
        commands[command]!();
        await settle();
        final discard = config.locale == 'ar' ? 'تجاهل' : 'Discard';
        expect(find.text(discard), findsOneWidget);
        expect(editor.canUndo, isTrue);
        expect(window.dragging, isFalse);
        await tester.tap(find.text(discard));
        await settle();
        if (action == 'new') {
          expect(find.byType(AlertDialog), findsOneWidget);
          await tester.enterText(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            ),
            'Replacement QA',
          );
          await tester.tap(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(ElevatedButton),
            ),
          );
          await settle();
        }
        final loaded = editor.state.project;
        expect(loaded.id, isNot(before.id));
        expect(loaded.title, 'Replacement QA');
        if (action == 'open-cancel') {
          await held.cancel();
        } else {
          await held.up();
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
        await settle();
        editor.undo();
        expect(editor.state.project, same(loaded));
        expect(tester.takeException(), isNull);
        await settle();
      });
    }
  }
}
