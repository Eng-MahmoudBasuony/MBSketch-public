import 'support/arb_catalog.dart';

import 'support/legacy_demo_project.dart';

// Prepared OFFLINE only. Never run; copy into an isolated authorized test tree
// only after the current frozen validation gate has completed.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/library/presentation/library_manager/library_manager.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'library_sidebar_workflow_test.dart' show LibrarySidebarFixture;
import 'preview_start_widget_test.dart'
    show DelayedPausePlatform, SilentAudioGlobal;

const validSvg =
    '<svg width="400" height="200"><rect width="400" height="200" fill="blue"/></svg>';
const warningSvg =
    '<svg width="10" height="10"><path d="M0 0H10" fill="none" stroke="black" stroke-width="2"/></svg>';

class BatchPicker extends FilePickerDarwin {
  final pending = <Completer<List<PlatformFile>>>[];
  final extensions = <List<String>?>[];
  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) {
    extensions.add(allowedExtensions);
    final gate = Completer<List<PlatformFile>>();
    pending.add(gate);
    return gate.future;
  }
}

final class BatchFile extends DarwinPlatformFile {
  BatchFile(String name) : super(name: name, uri: Uri.file('/qa/$name'));
  final started = Completer<void>();
  final bytes = Completer<Uint8List>();
  @override
  Future<Uint8List> readAsBytes() {
    started.complete();
    return bytes.future;
  }

  void text(String value) =>
      bytes.complete(Uint8List.fromList(utf8.encode(value)));
}

final class BatchPrefs extends InMemorySharedPreferencesAsync {
  BatchPrefs(String locale) : super.withData({'mbsketch.language': locale});
  bool failLibraryWrite = false;
  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (failLibraryWrite && key.startsWith('mbsketch.library.')) {
      throw StateError('QA disk full');
    }
    return super.setString(key, value, options);
  }
}

class BatchFixture {
  BatchFixture(this.tester, this.window, this.picker, this.prefs);
  final WidgetTester tester;
  final dynamic window;
  final BatchPicker picker;
  final BatchPrefs prefs;
  Future<void> until(bool Function() done) async => (() async {
    for (var i = 0; i < 300 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester
          .pump(const Duration(milliseconds: 10))
          .timeout(const Duration(seconds: 3));
    }
    expect(done(), isTrue, reason: 'Batch consumer boundary timed out');
  })();
  Future<void> settle() async => (() async {
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 40));
    }
  })();
  Future<void> tap(Finder finder) async {
    await tester.tap(finder);
    await settle();
  }

  String tr(String key) => expectedUiText(window.context as BuildContext, key);
  Finder get manager => find.byType(LibraryManager);
  Finder get importButton => find.descendant(
    of: manager,
    matching: find.widgetWithText(OutlinedButton, tr('Import SVG')),
  );
  Future<void> openManager() async {
    await tap(find.byTooltip(tr('Manage library')));
    expect(manager, findsOneWidget);
  }

  Future<void> importViaButton() async {
    await tap(importButton);
    await until(() => picker.pending.isNotEmpty);
  }

  Future<void> result() =>
      until(() => find.text(tr('SVG import results')).evaluate().isNotEmpty);
  Future<void> closeResult() => tap(
    find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(TextButton, tr('Close')),
    ),
  );
  static Future<BatchFixture> open(WidgetTester tester, String locale) async {
    final oldPrefs = SharedPreferencesAsyncPlatform.instance,
        oldPicker = FilePickerPlatform.instance;
    final oldAudio = AudioplayersPlatformInterface.instance,
        oldGlobal = GlobalAudioplayersPlatformInterface.instance;
    final picker = BatchPicker(), prefs = BatchPrefs(locale);
    SharedPreferencesAsyncPlatform.instance = prefs;
    FilePickerPlatform.instance = picker;
    AudioplayersPlatformInterface.instance = DelayedPausePlatform();
    GlobalAudioplayersPlatformInterface.instance = SilentAudioGlobal();
    tester.view.physicalSize = const Size(1360, 900);
    tester.view.devicePixelRatio = 1;
    rootBundle.clear();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      SharedPreferencesAsyncPlatform.instance = oldPrefs;
      FilePickerPlatform.instance = oldPicker;
      AudioplayersPlatformInterface.instance = oldAudio;
      GlobalAudioplayersPlatformInterface.instance = oldGlobal;
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      const MBSketchApp(demoProjectBuilder: legacyDemoProject, showDemo: true),
    );
    final f = BatchFixture(
      tester,
      tester.state(find.byType(EditorWindow)),
      picker,
      prefs,
    );
    await f.until(() => f.window.ready as bool);
    await f.settle();
    await f.openManager();
    return f;
  }
}

void main() {
  setUpAll(LibrarySidebarFixture.fonts);
  for (final locale in ['en', 'ar']) {
    testWidgets('batch actual manager valid/partial/warning results $locale', (
      tester,
    ) async {
      final f = await BatchFixture.open(tester, locale);
      final before = f.window.editor.state.project;
      final files = [
        BatchFile('valid.svg'),
        BatchFile('broken.svg'),
        BatchFile('unreadable.svg'),
        BatchFile('warning.svg'),
      ];
      await f.importViaButton();
      expect(f.picker.extensions.single, ['svg']);
      f.picker.pending.single.complete(files);
      await f.until(() => files[0].started.isCompleted);
      files[0].text(validSvg);
      await f.until(() => files[1].started.isCompleted);
      files[1].text('<svg><');
      await f.until(() => files[2].started.isCompleted);
      files[2].bytes.completeError(StateError('QA unreadable'));
      await f.until(() => files[3].started.isCompleted);
      files[3].text(warningSvg);
      await f.result();
      final graphics = f.window.libraryCubit.state.graphics as List<Graphic>;
      expect(graphics.map((g) => g.name), ['valid.svg', 'warning.svg']);
      expect(graphics.first.width, 250);
      expect(graphics.first.height, 125);
      expect(graphics.map((g) => g.id).toSet().length, 2);
      expect(f.window.editor.state.project, same(before));
      expect(find.text('broken.svg'), findsOneWidget);
      expect(find.text('unreadable.svg'), findsOneWidget);
      expect(find.text(f.tr('Could not import these files:')), findsOneWidget);
      expect(
        find.text(f.tr('Preview these graphics before exporting:')),
        findsOneWidget,
      );
      await f.closeResult();
    });
  }
  testWidgets(
    'empty native boundary selection shows no summary and changes nothing',
    (tester) async {
      final f = await BatchFixture.open(tester, 'en');
      final before = f.window.editor.state.project;
      await f.importViaButton();
      f.picker.pending.single.complete([]);
      await f.settle();
      expect(find.text('SVG import results'), findsNothing);
      expect(f.window.libraryCubit.state.graphics, isEmpty);
      expect(f.window.editor.state.project, same(before));
    },
  );
  testWidgets(
    'invalid-only batch still reports zero and original failed name',
    (tester) async {
      final f = await BatchFixture.open(tester, 'en');
      final file = BatchFile('bad.svg');
      await f.importViaButton();
      f.picker.pending.single.complete([file]);
      await f.until(() => file.started.isCompleted);
      file.text('<svg><');
      await f.result();
      expect(find.text('Imported 0 graphics.'), findsOneWidget);
      expect(find.text('bad.svg'), findsOneWidget);
      expect(f.window.libraryCubit.state.graphics, isEmpty);
    },
  );
  testWidgets('persist failure through manager feedback then retry succeeds', (
    tester,
  ) async {
    final f = await BatchFixture.open(tester, 'en');
    f.prefs.failLibraryWrite = true;
    Future<void> finishOne(String name, int index) async {
      final file = BatchFile(name);
      await f.importViaButton();
      f.picker.pending[index].complete([file]);
      await f.until(() => file.started.isCompleted);
      file.text(validSvg);
    }

    await finishOne('first.svg', 0);
    await f.until(
      () => find
          .text('Unable to update the library. Please try again.')
          .evaluate()
          .isNotEmpty,
    );
    expect(f.window.libraryCubit.state.graphics, isEmpty);
    expect(find.text('SVG import results'), findsNothing);
    f.prefs.failLibraryWrite = false;
    await finishOne('retry.svg', 1);
    await f.result();
    expect(
      (f.window.libraryCubit.state.graphics as List<Graphic>).single.name,
      'retry.svg',
    );
  });
  testWidgets(
    'closing manager during read does not cancel library import or summary',
    (tester) async {
      final f = await BatchFixture.open(tester, 'en');
      final file = BatchFile('late.svg');
      await f.importViaButton();
      f.picker.pending.single.complete([file]);
      await f.until(() => file.started.isCompleted);
      await f.tap(
        find.descendant(of: f.manager, matching: find.byTooltip('Close')),
      );
      expect(f.manager, findsNothing);
      file.text(validSvg);
      await f.result();
      expect(
        (f.window.libraryCubit.state.graphics as List<Graphic>).single.name,
        'late.svg',
      );
    },
  );
  testWidgets(
    'project and scene change during read do not retarget library ownership',
    (tester) async {
      final f = await BatchFixture.open(tester, 'en');
      final file = BatchFile('shared.svg');
      final store = f.window.art, library = f.window.libraryCubit;
      await f.importViaButton();
      f.picker.pending.single.complete([file]);
      await f.until(() => file.started.isCompleted);
      final project = DoodleProject(
        id: 'qa-next',
        scenes: [
          Scene(id: 'qa-scene-a'),
          Scene(id: 'qa-scene-b'),
        ],
      );
      f.window.editor.load(project);
      f.window.editor.selectScene(1);
      await f.settle();
      final current = f.window.editor.state.project;
      file.text(validSvg);
      await f.result();
      expect(f.window.art, same(store));
      expect(f.window.libraryCubit, same(library));
      expect(f.window.editor.state.project, same(current));
      expect(
        (library.state.graphics as List<Graphic>).single.name,
        'shared.svg',
      );
    },
  );
  testWidgets('manager query persists and additions filter by current query', (
    tester,
  ) async {
    final f = await BatchFixture.open(tester, 'en');
    final input = find.descendant(
      of: f.manager,
      matching: find.byType(TextField),
    );
    await tester.enterText(input, 'keep');
    await f.until(() => f.window.libraryCubit.state.graphicsQuery == 'keep');
    final keep = BatchFile('keep.svg'), other = BatchFile('other.svg');
    await f.importViaButton();
    f.picker.pending.single.complete([keep, other]);
    await f.until(() => keep.started.isCompleted);
    keep.text(validSvg);
    await f.until(() => other.started.isCompleted);
    other.text(validSvg);
    await f.result();
    expect(find.text('Imported 2 graphics.'), findsOneWidget);
    expect(f.window.libraryCubit.state.graphicsQuery, 'keep');
    expect(
      (f.window.libraryCubit.state.graphics as List<Graphic>).map(
        (g) => g.name,
      ),
      ['keep.svg'],
    );
    await f.closeResult();
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: input, matching: find.byType(EditableText)),
          )
          .controller
          .text,
      'keep',
    );
    await f.tap(
      find.descendant(of: f.manager, matching: find.byTooltip('Close')),
    );
    await f.settle();
    expect(f.window.libraryCubit.state.graphicsQuery, '');
    expect(
      (f.window.libraryCubit.state.graphics as List<Graphic>).map(
        (g) => g.name,
      ),
      ['keep.svg', 'other.svg'],
    );
  });
  testWidgets(
    'concurrent callbacks persist in completion order without deduplication',
    (tester) async {
      final f = await BatchFixture.open(tester, 'en');
      final before = f.window.editor.state.project;
      // Actual owner handler called twice: manager has no busy state during picker/read.
      // Futures settle only when their individual result dialogs are closed.
      var aDone = false, bDone = false;
      final a = (f.window.importLibrarySvgs() as Future<void>).whenComplete(
        () => aDone = true,
      );
      final b = (f.window.importLibrarySvgs() as Future<void>).whenComplete(
        () => bDone = true,
      );
      await f.until(() => f.picker.pending.length == 2);
      final af = BatchFile('same.svg'), bf = BatchFile('same.svg');
      f.picker.pending[0].complete([af]);
      f.picker.pending[1].complete([bf]);
      await f.until(() => af.started.isCompleted && bf.started.isCompleted);
      bf.text(validSvg.replaceFirst('blue', 'red'));
      await f.result();
      await f.closeResult();
      await f.until(() => bDone);
      await tester.runAsync(() => b.timeout(const Duration(seconds: 3)));
      af.text(validSvg);
      await f.result();
      await f.closeResult();
      await f.until(() => aDone);
      await tester.runAsync(() => a.timeout(const Duration(seconds: 3)));
      final added = f.window.libraryCubit.state.graphics as List<Graphic>;
      expect(added.length, 2);
      expect(added.map((g) => g.id).toSet().length, 2);
      expect(added.map((g) => g.svg!.contains('red')), [true, false]);
      expect(f.window.editor.state.project, same(before));
    },
  );
  testWidgets(
    'editor disposal while read pending suppresses result and closed-library write',
    (tester) async {
      final f = await BatchFixture.open(tester, 'en');
      final library = f.window.libraryCubit;
      final file = BatchFile('closed.svg');
      var done = false;
      final pending = (f.window.importLibrarySvgs() as Future<void>)
          .whenComplete(() => done = true);
      await f.until(() => f.picker.pending.length == 1);
      f.picker.pending.single.complete([file]);
      await f.until(() => file.started.isCompleted);
      await tester.pumpWidget(const SizedBox());
      await f.settle();
      file.text(validSvg);
      await f.until(() => done);
      await tester.runAsync(() => pending.timeout(const Duration(seconds: 3)));
      expect(library.isClosed, isTrue);
      expect(library.state.graphics, isEmpty);
      expect(find.text('SVG import results'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
