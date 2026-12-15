import 'support/ui_golden_profile.dart';
import 'support/legacy_demo_project.dart';
import 'support/async_test_driver.dart';

import 'dart:async';
import 'dart:io';

import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/layers/presentation/layer_panel/widgets/layer_header.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

const importSvgFixture =
    '<svg width="500" height="200"><rect width="500" height="200" fill="black"/></svg>';

void main() {
  // Keep the historical Flutter host while specifying desktop layer targets.
  // Global platform changes alter unrelated dialogs and native integration.
  setUp(() => rootBundle.clear());
  setUpAll(() async {
    await initializeUiGoldenProfile();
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
      'single SVG ${config.locale} keeps picker, dimensions, library, scene and undo behavior',
      (tester) async {
        tester.view.physicalSize = Size(config.width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final preferences = SharedPreferencesAsyncPlatform.instance;
        SharedPreferencesAsyncPlatform.instance =
            InMemorySharedPreferencesAsync.withData({
              'mbsketch.language': config.locale,
            });
        final previousPicker = FilePickerPlatform.instance;
        final picker = FilePickerDarwin();
        FilePickerPlatform.instance = picker;
        final temp = Directory.systemTemp.createTempSync('svg-import-test-');
        final good = File('${temp.path}/fixture.svg')
          ..writeAsStringSync(importSvgFixture);
        final broken = File('${temp.path}/broken.svg')
          ..writeAsStringSync('<svg><');
        addTearDown(() => temp.deleteSync(recursive: true));
        List<Map<String, Object>>? response;
        final calls = <MethodCall>[];
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(picker.methodChannel, (call) async {
              calls.add(call);
              return response;
            });
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          SharedPreferencesAsyncPlatform.instance = preferences;
          FilePickerPlatform.instance = previousPicker;
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
              .setMockMethodCallHandler(picker.methodChannel, null);
        });
        await tester.pumpWidget(
          const LayerInteractionTheme(
            platform: TargetPlatform.macOS,
            child: MBSketchApp(
              demoProjectBuilder: legacyDemoProject,
              showDemo: true,
              initialAppearance: AppearanceState(
                palette: AppearancePalette.classic,
              ),
            ),
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        final EditorCubit editor = window.editor;
        final LibraryCubit library = window.libraryCubit;
        await (() async {
          for (var i = 0; i < 200 && !(window.ready as bool); i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 20)),
            );
            await tester.pump(const Duration(milliseconds: 20));
          }
        })();
        expect(window.ready, true);
        await tester.pump();
        final original = editor.state.project;
        final libraryCount = library.state.graphics.length;
        response = [
          {'name': 'fixture.svg', 'path': good.path, 'size': good.lengthSync()},
        ];
        await (() async {
          if (config.locale == 'en') {
            await tester.tap(find.text('Import SVG'));
            for (
              var i = 0;
              i < 200 && library.state.graphics.length == libraryCount;
              i++
            ) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)),
              );
              await tester.pump();
            }
            expect(library.state.graphics.length, libraryCount + 1);
          } else {
            var done = false;
            final operation = (window.importSvg() as Future<void>).whenComplete(
              () => done = true,
            );
            for (var i = 0; i < 200 && !done; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 10)),
              );
              await tester.pump();
            }
            await pumpPendingOperation(tester, operation, maxFrames: 500);
          }
        })();
        await tester.pump();
        final added = editor.state.scene.graphics.last;
        expect(added.svg, importSvgFixture);
        expect(added.name, 'fixture.svg');
        expect(added.width, 250);
        expect(added.height, 100);
        expect(library.state.graphics.length, libraryCount + 1);
        expect(library.state.graphics.last.id, isNot(added.id));
        expect(editor.canUndo, true);
        await (() async {
          for (var i = 0; i < 200 && editor.state.busy; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
        })();
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MBSketchApp),
          matchesUiGoldenFile('goldens/svg-import-${config.locale}.png'),
        );
        editor.undo();
        expect(editor.state.project, same(original));
        editor.redo();
        expect(editor.state.scene.graphics.last.id, added.id);
        final afterImport = editor.state.project;
        response = null;
        await (() async {
          var done = false;
          final operation = (window.importSvg() as Future<void>).whenComplete(
            () => done = true,
          );
          for (var i = 0; i < 200 && !done; i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
          await pumpPendingOperation(tester, operation, maxFrames: 500);
        })();
        expect(editor.state.project, same(afterImport));
        expect(library.state.graphics.length, libraryCount + 1);
        expect((calls.first.arguments as Map)['allowedExtensions'], ['svg']);
        expect((calls.last.arguments as Map)['initialDirectory'], temp.path);
        response = [
          {
            'name': 'broken.svg',
            'path': broken.path,
            'size': broken.lengthSync(),
          },
        ];
        await tester.runAsync(() async {
          await expectLater(
            window.importSvg() as Future<void>,
            throwsA(isA<Exception>()),
          );
        });
        expect(editor.state.project, same(afterImport));
        expect(library.state.graphics.length, libraryCount + 1);
      },
    );
  }
  for (final action in ['project', 'scene', 'edit', 'close', 'cancel']) {
    testWidgets('SVG picker awaiting result: $action', (tester) async {
      tester.view.physicalSize = const Size(1360, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final preferences = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final previousPicker = FilePickerPlatform.instance;
      final picker = FilePickerDarwin();
      FilePickerPlatform.instance = picker;
      final temp = Directory.systemTemp.createTempSync('svg-import-test-');
      final good = File('${temp.path}/fixture.svg')
        ..writeAsStringSync(importSvgFixture);
      addTearDown(() => temp.deleteSync(recursive: true));
      List<Map<String, Object>>? response;
      final calls = <MethodCall>[];
      Completer<List<Map<String, Object>>?>? pickerGate;
      var picked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(picker.methodChannel, (call) async {
            calls.add(call);
            picked = true;
            return pickerGate == null ? response : await pickerGate.future;
          });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        SharedPreferencesAsyncPlatform.instance = preferences;
        FilePickerPlatform.instance = previousPicker;
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(picker.methodChannel, null);
      });
      await tester.pumpWidget(
        const LayerInteractionTheme(
          platform: TargetPlatform.macOS,
          child: MBSketchApp(
            demoProjectBuilder: legacyDemoProject,
            showDemo: true,
          ),
        ),
      );
      final dynamic window = tester.state(find.byType(EditorWindow));
      final EditorCubit editor = window.editor;
      final LibraryCubit library = window.libraryCubit;
      await (() async {
        for (var i = 0; i < 200 && !(window.ready as bool); i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
      })();
      expect(window.ready, true);

      editor.load(
        DoodleProject(
          id: 'picker-project',
          scenes: [
            Scene(id: 'first'),
            Scene(id: 'second'),
          ],
        ),
      );
      response = [
        {'name': 'fixture.svg', 'path': good.path, 'size': good.lengthSync()},
      ];
      final libraryCount = library.state.graphics.length;
      pickerGate = Completer<List<Map<String, Object>>?>();
      await (() async {
        final pending = window.importSvg() as Future<void>;
        for (var i = 0; i < 200 && !picked; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        expect(picked, true);
        switch (action) {
          case 'project':
            editor.load(DoodleProject(id: 'another'));
          case 'scene':
            editor.selectScene(1);
          case 'edit':
            editor.change(
              editor.state.project.copyWith(title: 'Edited while picking'),
            );
          case 'close':
            await tester.pumpWidget(const SizedBox());
          case 'cancel':
            response = null;
        }
        pickerGate!.complete(response);
        var done = false;
        final completed = pending.whenComplete(() => done = true);
        for (var i = 0; i < 300 && !done; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump();
        }
        await pumpPendingOperation(tester, completed, maxFrames: 500);
      })();
      final kept = action != 'close' && action != 'cancel';
      expect(library.state.graphics.length, libraryCount + (kept ? 1 : 0));
      expect(editor.state.scene.graphics.length, action == 'edit' ? 1 : 0);
      if (action == 'edit') {
        expect(editor.state.project.title, 'Edited while picking');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
