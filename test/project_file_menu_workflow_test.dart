import 'support/arb_catalog.dart';

// Prospective new test: offline preparation only; never executed yet.
// Intended placement: test/project_file_menu_workflow_test.dart in an isolated
// reviewed checkout after the current frozen validation tree is released.
import 'dart:async';

import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/design_system/presentation/menus/app_menu.dart';

import 'library_sidebar_workflow_test.dart';

class ProjectFileMenuFixture {
  ProjectFileMenuFixture(this.base);
  final LibrarySidebarFixture base;
  dynamic get window => base.window;
  WidgetTester get tester => base.tester;
  Finder get button => find.byWidgetPredicate(
    (w) =>
        w is AppMenuButton<String> &&
        w.tooltip == expectedUiText(window.context as BuildContext, 'File'),
  );
  Finder get popupItems =>
      find.byWidgetPredicate((w) => w is PopupMenuItem<String>);
  List<PopupMenuItem<String>> get items =>
      tester.widgetList<PopupMenuItem<String>>(popupItems).toList();
  PopupMenuItem<String> item(String value) =>
      items.singleWhere((w) => w.value == value);
  Future<void> open() async {
    await tester.tap(button);
    await base.settle();
  }

  Future<void> dismiss() async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await base.settle();
    expect(popupItems, findsNothing);
  }

  String? get focusedItem => FocusManager.instance.primaryFocus?.context
      ?.findAncestorWidgetOfExactType<AppMenuItem<String>>()
      ?.value;
  Future<void> barrierDismiss() async {
    await tester.tapAt(const Offset(4, 800));
    await base.settle();
    expect(popupItems, findsNothing);
  }

  Future<void> choose(String value) async {
    final target = find.byWidgetPredicate(
      (w) => w is PopupMenuItem<String> && w.value == value,
    );
    await base.tap(target);
  }

  static Future<ProjectFileMenuFixture> create(
    WidgetTester tester, {
    String locale = 'en',
    double width = 601,
  }) async {
    final base = await LibrarySidebarFixture.open(tester, locale: locale);
    tester.view.physicalSize = Size(width, 900);
    await base.settle();
    final f = ProjectFileMenuFixture(base);
    expect(f.button, findsOneWidget);
    return f;
  }
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    for (final width in [599.0, 600.0, 601.0]) {
      testWidgets('real File compact/order/launcher $locale $width', (
        tester,
      ) async {
        final f = await ProjectFileMenuFixture.create(
          tester,
          locale: locale,
          width: width,
        );
        final button = tester.widget<AppMenuButton<String>>(f.button);
        expect(button.icon != null, width < 600);
        expect(button.child != null, width >= 600);
        await f.open();
        expect(f.items.map((w) => w.value), [
          'new',
          'open',
          'save',
          'saveCopy',
          'close',
        ]);
        expect(f.item('save').enabled, isTrue);
        expect(
          find.text(
            expectedUiText(f.window.context as BuildContext, 'Save Project'),
          ),
          findsOneWidget,
        );
        await f.choose('close');
        expect(f.window.launched, isFalse);
        await f.open();
        expect(f.items.map((w) => w.value), ['new', 'open']);
        await f.dismiss();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('File reads launched transition before next build', (
    tester,
  ) async {
    final f = await ProjectFileMenuFixture.create(tester);
    final before = tester.widget<AppMenuButton<String>>(f.button);
    // Invoke the actual existing consumer Close action, without fabricating state.
    before.onSelected('close');
    await tester.runAsync(() async {
      for (var i = 0; i < 100 && f.window.launched; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
    });
    expect(f.window.launched, isFalse);
    expect(tester.widget<AppMenuButton<String>>(f.button), same(before));
    await tester.tap(f.button);
    await f.base.settle();
    expect(f.items.map((w) => w.value), ['new', 'open']);
    final focusBefore = FocusManager.instance.primaryFocus?.debugLabel;
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await f.base.settle();
    // Reference observation: pre-frame Close action + opening its old button
    // does not dismiss on Escape; ordinary post-frame openings do dismiss.
    expect(f.items.map((w) => w.value), ['new', 'open']);
    // QA keyboard/bounds trace is preserved verbatim in raw evidence.
    // ignore: avoid_print
    print(
      'QA pre-frame-close Escape focusBefore=$focusBefore focusAfter=${FocusManager.instance.primaryFocus?.debugLabel} focusedItem=${f.focusedItem}',
    );
    await f.barrierDismiss();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'File reads live save identity before next build; opened popup is snapshot',
    (tester) async {
      final f = await ProjectFileMenuFixture.create(tester);
      final original = f.window.editor.state.project;
      final before = tester.widget<AppMenuButton<String>>(f.button);
      // Cubit state changes synchronously; the listener schedules a later frame.
      // Actual button invocation here intentionally has no intervening pump.
      f.window.projectSave.attach(
        path: '/qa-only-synthetic.mbsketch',
        contents: original.encode(),
      );
      expect(tester.widget<AppMenuButton<String>>(f.button), same(before));
      await tester.tap(f.button);
      await f.base.settle();
      expect(
        find.text(
          expectedUiText(f.window.context as BuildContext, 'Update Project'),
        ),
        findsOneWidget,
      );
      expect(f.item('save').enabled, isTrue);
      f.window.projectSave.attach();
      await f.base.settle();
      // Popup route items were built at opening; owner updates are not a new menu.
      expect(
        find.text(
          expectedUiText(f.window.context as BuildContext, 'Update Project'),
        ),
        findsOneWidget,
      );
      await f.dismiss();
      await f.open();
      expect(
        find.text(
          expectedUiText(f.window.context as BuildContext, 'Save Project'),
        ),
        findsOneWidget,
      );
      await f.dismiss();
      expect(f.window.editor.state.project, same(original));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'File pending save pre-frame and open-popup enablement; cancel cleanup',
    (tester) async {
      final f = await ProjectFileMenuFixture.create(tester);
      final previous = FilePickerPlatform.instance;
      FilePickerDarwin.registerWith();
      final pending = Completer<Object?>();
      const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
      var entered = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) {
        if (call.method == 'save') {
          entered = true;
          return pending.future;
        }
        return Future<Object?>.value();
      });
      addTearDown(() {
        if (!pending.isCompleted) pending.complete(null);
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        );
        FilePickerPlatform.instance = previous;
      });
      final original = f.window.editor.state.project;
      final before = tester.widget<AppMenuButton<String>>(f.button);
      final saving = f.window.projectSave.save(original) as Future<bool>;
      expect(f.window.projectSave.state.saving, isTrue);
      expect(tester.widget<AppMenuButton<String>>(f.button), same(before));
      await tester.tap(f.button);
      await f.base.until(() => entered);
      await f.base.settle();
      expect(
        find.text(
          expectedUiText(f.window.context as BuildContext, 'Saving project…'),
        ),
        findsOneWidget,
      );
      expect(f.item('save').enabled, isFalse);
      expect(f.item('saveCopy').enabled, isFalse);
      expect(f.item('close').enabled, isTrue);
      pending.complete(null);
      await tester.runAsync(() => saving.timeout(const Duration(seconds: 3)));
      await f.base.settle();
      expect(f.window.projectSave.state.saving, isFalse);
      // Already opened items remain disabled until dismissal/reopening.
      expect(f.item('save').enabled, isFalse);
      await f.dismiss();
      await f.open();
      expect(f.item('save').enabled, isTrue);
      expect(
        find.text(
          expectedUiText(f.window.context as BuildContext, 'Save Project'),
        ),
        findsOneWidget,
      );
      await f.dismiss();
      expect(f.window.editor.state.project, same(original));
      expect(tester.takeException(), isNull);
    },
  );

  for (final action in ['new', 'close']) {
    testWidgets('actual File dirty $action Cancel retains project/history', (
      tester,
    ) async {
      final f = await ProjectFileMenuFixture.create(tester);
      final editor = f.window.editor;
      final graphic = editor.state.scene.graphics.first;
      editor.select(graphic.id);
      editor.updateGraphic(graphic.copyWith(x: graphic.x + 1));
      await f.base.settle();
      final project = editor.state.project;
      final selection = editor.state.selection;
      await f.open();
      await f.choose(action);
      expect(find.text('Unsaved changes'), findsOneWidget);
      await f.base.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cancel'),
        ),
      );
      expect(editor.state.project, same(project));
      expect(editor.state.selection, selection);
      expect(editor.canUndo, isTrue);
      expect(f.window.launched, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('actual File keyboard dispatch New then name Cancel', (
    tester,
  ) async {
    final f = await ProjectFileMenuFixture.create(tester);
    final original = f.window.editor.state.project;
    await f.open();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await f.base.settle();
    // QA keyboard/bounds trace is preserved verbatim in raw evidence.
    // ignore: avoid_print
    print(
      'QA keyboard before Enter focusedItem=${f.focusedItem} focus=${FocusManager.instance.primaryFocus?.debugLabel}',
    );
    expect(f.focusedItem, 'new');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await f.base.settle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await f.base.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Cancel'),
      ),
    );
    expect(f.window.editor.state.project, same(original));
    expect(f.window.launched, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('real File controlled update failure then retry', (tester) async {
    final f = await ProjectFileMenuFixture.create(tester);
    const channel = MethodChannel('miguelruivo.flutter.plugins.filepicker');
    var fail = true;
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      if (call.method == 'updateProject') {
        calls++;
        if (fail) {
          throw PlatformException(code: 'qa-save', message: 'QA save failure');
        }
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    final original = f.window.editor.state.project;
    f.window.projectSave.attach(
      path: '/qa-only-synthetic.mbsketch',
      contents: original.encode(),
    );
    await f.base.settle();
    await f.open();
    await f.choose('save');
    await f.base.until(() => calls == 1 && !f.window.projectSave.state.saving);
    expect(find.text('QA save failure'), findsOneWidget);
    expect(f.window.editor.state.project, same(original));
    expect(f.window.projectSave.state.path, '/qa-only-synthetic.mbsketch');
    expect(f.window.projectSave.state.contents, original.encode());
    fail = false;
    await f.open();
    await f.choose('save');
    await f.base.until(() => calls == 2 && !f.window.projectSave.state.saving);
    expect(
      find.text(
        expectedUiText(f.window.context as BuildContext, 'Project updated'),
      ),
      findsOneWidget,
    );
    expect(f.window.editor.state.project, same(original));
    expect(tester.takeException(), isNull);
  });

  testWidgets('real File Tab ShiftTab item trace', (tester) async {
    final f = await ProjectFileMenuFixture.create(tester);
    await f.open();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await f.base.settle();
    final first = f.focusedItem;
    // QA keyboard/bounds trace is preserved verbatim in raw evidence.
    // ignore: avoid_print
    print('QA File first Tab=$first');
    expect(first, isNotNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await f.base.settle();
    final second = f.focusedItem;
    // QA keyboard/bounds trace is preserved verbatim in raw evidence.
    // ignore: avoid_print
    print('QA File second Tab=$second');
    expect(second, isNotNull);
    expect(second, isNot(first));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await f.base.settle();
    expect(f.focusedItem, first);
    await f.dismiss();
    expect(tester.takeException(), isNull);
  });

  testWidgets('real File resize600 bounds and resource identity', (
    tester,
  ) async {
    final f = await ProjectFileMenuFixture.create(tester, width: 599);
    final editor = f.window.editor, art = f.window.art, audio = f.window.audio;
    final transform = f.window.transform, projectSave = f.window.projectSave;
    final project = editor.state.project;
    for (final width in [599.0, 600.0, 601.0, 600.0, 599.0]) {
      tester.view.physicalSize = Size(width, 900);
      await f.base.settle();
      final bounds = tester.getRect(f.button);
      expect(bounds.width, greaterThan(0));
      expect(bounds.height, greaterThan(0));
      expect(bounds.height, lessThanOrEqualTo(48));
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(width));
      // QA keyboard/bounds trace is preserved verbatim in raw evidence.
      // ignore: avoid_print
      print('QA File resize width=$width rect=$bounds');
      final button = tester.widget<AppMenuButton<String>>(f.button);
      expect(button.icon != null, width < 600);
      await f.open();
      expect(f.items.map((w) => w.value), [
        'new',
        'open',
        'save',
        'saveCopy',
        'close',
      ]);
      await f.dismiss();
      expect(f.window.editor, same(editor));
      expect(f.window.art, same(art));
      expect(f.window.audio, same(audio));
      expect(f.window.transform, same(transform));
      expect(f.window.projectSave, same(projectSave));
      expect(editor.state.project, same(project));
      expect(tester.takeException(), isNull);
    }
  });
}
