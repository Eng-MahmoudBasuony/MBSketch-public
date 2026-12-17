import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/text_editing/presentation/text_editor/text_editor_dialog.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'legacy_demo_project.dart';

Finder blackSwatch() => find.byWidgetPredicate(
  (w) =>
      w is Container &&
      w.constraints?.maxWidth == 36 &&
      w.decoration is BoxDecoration &&
      (w.decoration as BoxDecoration).color == const Color(0xff000000),
);

Future<void> loadFocusFonts() async {
  for (final f in [
    ('Inter', 'assets/fonts/Inter-Regular.ttf'),
    ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
    ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
  ]) {
    await (FontLoader(f.$1)..addFont(rootBundle.load(f.$2))).load();
  }
}

Future<
  ({
    dynamic window,
    EditorCubit editor,
    Graphic original,
    Future<void> Function() settle,
  })
>
openFocusFixture(WidgetTester tester, String language, double width) async {
  rootBundle.clear();
  final prefs = SharedPreferencesAsyncPlatform.instance;
  SharedPreferencesAsyncPlatform.instance =
      InMemorySharedPreferencesAsync.withData({'mbsketch.language': language});
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    SharedPreferencesAsyncPlatform.instance = prefs;
  });
  await tester.pumpWidget(
    const MBSketchApp(demoProjectBuilder: legacyDemoProject, showDemo: true),
  );
  final dynamic window = tester.state(find.byType(EditorWindow));
  final EditorCubit editor = window.editor;
  Future<void> settle() async {
    for (var i = 0; i < 300; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 30));
      final dialogs = find.byType(TextEditorDialog);
      final dynamic dialog = dialogs.evaluate().isEmpty
          ? null
          : tester.state(dialogs);
      if (!editor.state.busy &&
          window.ready == true &&
          (dialog == null || !dialog.cubit.state.busy)) {
        break;
      }
    }

    await tester.pumpAndSettle();
  }

  await settle();
  final original = Graphic(text: 'عربي English draft 123', color: 0xffe53935);
  editor.add(original);
  await settle();
  return (window: window, editor: editor, original: original, settle: settle);
}

void expectSelectionColor(Graphic graphic, TextSelection range, int base) {
  expect(graphic.color, base);
  final runs = resolveTextRuns(graphic.text!, graphic.formatRuns);
  expect(
    [
      for (final run in runs)
        for (var i = 0; i < run.length; i++) run.color ?? base,
    ],
    [
      for (var i = 0; i < graphic.text!.length; i++)
        i >= range.start && i < range.end ? 0xff000000 : base,
    ],
  );
}
