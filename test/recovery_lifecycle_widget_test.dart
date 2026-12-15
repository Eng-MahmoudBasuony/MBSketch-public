import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker_darwin/file_picker_darwin.dart';
import 'package:file_picker_platform_interface/file_picker_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _Preferences extends SharedPreferencesAsyncPlatform {
  _Preferences(Map<String, Object> data)
    : delegate = InMemorySharedPreferencesAsync.withData(data);
  final InMemorySharedPreferencesAsync delegate;
  final writes = <String>[];
  final pending = <Completer<void>>[];
  bool hold = false;

  @override
  Future<void> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) async {
    if (key == 'opendoodler.recovery') {
      writes.add(value);
      if (hold) {
        final gate = Completer<void>();
        pending.add(gate);
        await gate.future;
      }
    }
    await delegate.setString(key, value, options);
  }

  @override
  Future<void> setBool(
    String key,
    bool value,
    SharedPreferencesOptions options,
  ) async {
    await delegate.setBool(key, value, options);
  }

  @override
  Future<void> setInt(
    String key,
    int value,
    SharedPreferencesOptions options,
  ) async {
    await delegate.setInt(key, value, options);
  }

  @override
  Future<void> setDouble(
    String key,
    double value,
    SharedPreferencesOptions options,
  ) async {
    await delegate.setDouble(key, value, options);
  }

  @override
  Future<void> setStringList(
    String key,
    List<String> value,
    SharedPreferencesOptions options,
  ) async {
    await delegate.setStringList(key, value, options);
  }

  @override
  Future<String?> getString(String key, SharedPreferencesOptions options) =>
      delegate.getString(key, options);

  @override
  Future<bool?> getBool(String key, SharedPreferencesOptions options) =>
      delegate.getBool(key, options);

  @override
  Future<int?> getInt(String key, SharedPreferencesOptions options) =>
      delegate.getInt(key, options);

  @override
  Future<double?> getDouble(String key, SharedPreferencesOptions options) =>
      delegate.getDouble(key, options);

  @override
  Future<List<String>?> getStringList(
    String key,
    SharedPreferencesOptions options,
  ) => delegate.getStringList(key, options);

  @override
  Future<void> clear(
    ClearPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) async {
    await delegate.clear(parameters, options);
  }

  @override
  Future<Map<String, Object>> getPreferences(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) => delegate.getPreferences(parameters, options);
  @override
  Future<Set<String>> getKeys(
    GetPreferencesParameters parameters,
    SharedPreferencesOptions options,
  ) => delegate.getKeys(parameters, options);
}

void main() {
  setUp(() => rootBundle.clear());
  setUpAll(() async {
    for (final font in [
      ('Inter', 'assets/fonts/Inter-Regular.ttf'),
      ('Tajawal', 'assets/fonts/Tajawal-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      await (FontLoader(font.$1)..addFont(rootBundle.load(font.$2))).load();
    }
  });

  Future<dynamic> start(WidgetTester tester, _Preferences prefs) async {
    tester.view.physicalSize = const Size(1360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final previous = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance = prefs;
    addTearDown(() async {
      for (final gate in prefs.pending) {
        if (!gate.isCompleted) gate.complete();
      }
      await tester.pumpWidget(const SizedBox());
      SharedPreferencesAsyncPlatform.instance = previous;
    });
    await tester.pumpWidget(const MBSketchApp());
    final dynamic window = tester.state(find.byType(EditorWindow));
    await (() async {
      for (var i = 0; i < 250 && !(window.ready as bool); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
    })();
    expect(window.ready, true);
    // The intro emits transition at the end of its frame; render the destination
    // without advancing the recovery timer before returning to interactions.
    await tester.pump();
    return window;
  }

  Future<void> drain(WidgetTester tester) async {
    await tester.pump();
    await (() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump();
    })();
  }

  for (final entry in ['New', 'Open', 'Recent', 'Recover']) {
    testWidgets(
      '$entry actual entry retains load-before-launch recovery scheduling',
      (tester) async {
        final project = DoodleProject(title: 'QA $entry');
        final prefs = _Preferences({
          'mbsketch.language': 'en',
          if (entry == 'Recover') 'opendoodler.recovery': project.encode(),
          if (entry == 'Recent')
            'opendoodler.recent': jsonEncode([project.toJson()]),
        });
        final window = await start(tester, prefs);
        expect(window.launched, false);
        final EditorCubit editor = window.editor;
        editor.select(null); // Launcher emissions do not set previous/schedule.
        await tester.pump(const Duration(seconds: 3));
        expect(prefs.writes, isEmpty);
        switch (entry) {
          case 'New':
            await tester.tap(find.text('New Project').last);
            await tester.pump();
            await tester.enterText(find.byType(TextFormField), project.title);
            await tester.tap(find.text('Create'));
          case 'Recover':
            await tester.tap(find.text('Restore'));
          case 'Recent':
            await tester.ensureVisible(find.text(project.title));
            await tester.pumpAndSettle();
            await tester.tap(find.text(project.title));
          case 'Open':
            final picker = FilePickerDarwin();
            final previousPicker = FilePickerPlatform.instance;
            FilePickerPlatform.instance = picker;
            final directory = Directory.systemTemp.createTempSync(
              'recovery-entry-',
            );
            final file = File('${directory.path}/qa.json')
              ..writeAsStringSync(project.encode());
            tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
              picker.methodChannel,
              (call) async => [
                {
                  'name': 'qa.json',
                  'path': file.path,
                  'size': file.lengthSync(),
                },
              ],
            );
            addTearDown(() {
              FilePickerPlatform.instance = previousPicker;
              tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
                picker.methodChannel,
                null,
              );
              directory.deleteSync(recursive: true);
            });
            await tester.tap(find.text('Open Project').last);
        }
        await drain(tester);
        await (() async {
          for (var i = 0; i < 250 && !(window.launched as bool); i++) {
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 10)),
            );
            await tester.pump();
          }
        })();
        expect(window.launched, true);
        expect(editor.state.project.title, project.title);
        expect(prefs.writes, isEmpty);
        await tester.pump(const Duration(seconds: 2));
        expect(prefs.writes, hasLength(1));
        expect(DoodleProject.decode(prefs.writes.single).title, project.title);
      },
    );
  }

  testWidgets(
    'identity, debounce, load, Close Project and dispose keep existing timing',
    (tester) async {
      final project = DoodleProject(title: 'Recovery original');
      final prefs = _Preferences({
        'mbsketch.language': 'en',
        'opendoodler.recovery': project.encode(),
      });
      final window = await start(tester, prefs);
      final EditorCubit editor = window.editor;
      await tester.tap(find.text('Restore'));
      await drain(tester);
      await tester.pump(const Duration(seconds: 1));
      editor.select(
        null,
      ); // Selection emits the identical project: no timer reset.
      await tester.pump(const Duration(seconds: 1));
      expect(prefs.writes, hasLength(1));
      editor.change(editor.state.project.copyWith(title: 'First'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      editor.change(editor.state.project.copyWith(title: 'Latest'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1999));
      expect(prefs.writes, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(DoodleProject.decode(prefs.writes.last).title, 'Latest');
      final loaded = DoodleProject(title: 'Different loaded project');
      editor.load(loaded);
      await drain(tester);
      final VoidCallback close = window.nativeCommands(
        editor.state,
      )['Close Project'];
      close();
      await tester.pump();
      expect(window.launched, false);
      await tester.pump(const Duration(seconds: 2));
      expect(DoodleProject.decode(prefs.writes.last).id, loaded.id);
      // An emission while unlaunched does not schedule another write.
      editor.change(loaded.copyWith(title: 'Unlaunched edit'));
      await tester.pump(const Duration(seconds: 3));
      expect(prefs.writes, hasLength(3));
      await tester.tap(find.text('Restore'));
      await drain(tester);
      final count = prefs.writes.length;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
      expect(prefs.writes, hasLength(count));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'in-flight recovery writes remain ordered; late errors are guarded',
    (tester) async {
      final project = DoodleProject(title: 'Recovery original');
      final prefs = _Preferences({
        'mbsketch.language': 'en',
        'opendoodler.recovery': project.encode(),
      })..hold = true;
      final window = await start(tester, prefs);
      final EditorCubit editor = window.editor;
      await tester.tap(find.text('Restore'));
      await drain(tester);
      await tester.pump(const Duration(seconds: 2));
      editor.change(editor.state.project.copyWith(title: 'Second'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(prefs.pending, hasLength(1));
      prefs.pending[0].complete();
      await tester.pump();
      expect(prefs.pending, hasLength(2));
      expect(
        DoodleProject.decode(
          (await prefs.getString(
            'opendoodler.recovery',
            const SharedPreferencesOptions(),
          ))!,
        ).title,
        project.title,
      );
      prefs.pending[1].complete();
      await tester.pump();
      expect(
        DoodleProject.decode(
          (await prefs.getString(
            'opendoodler.recovery',
            const SharedPreferencesOptions(),
          ))!,
        ).title,
        'Second',
      );
      editor.change(editor.state.project.copyWith(title: 'Fails'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      prefs.pending[2].completeError(StateError('QA recovery failure'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.textContaining('Recovery save failed:'), findsOneWidget);
      editor.change(editor.state.project.copyWith(title: 'Fails after close'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      editor.change(
        editor.state.project.copyWith(title: 'Succeeds after close'),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(prefs.pending, hasLength(4));
      await tester.pumpWidget(const SizedBox());
      prefs.pending[3].completeError(StateError('QA late recovery failure'));
      await tester.pump();
      expect(prefs.pending, hasLength(5));
      prefs.pending[4].complete();
      await tester.pump();
      expect(
        DoodleProject.decode(
          (await prefs.getString(
            'opendoodler.recovery',
            const SharedPreferencesOptions(),
          ))!,
        ).title,
        'Succeeds after close',
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Recovery save failed:'), findsNothing);
    },
  );
}
