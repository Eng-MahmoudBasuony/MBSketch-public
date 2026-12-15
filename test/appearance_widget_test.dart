import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/appearance/data/appearance_store.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

final class _FailingAppearanceWrites extends InMemorySharedPreferencesAsync {
  _FailingAppearanceWrites() : super.empty();
  @override
  Future<bool> setString(
    String key,
    String value,
    SharedPreferencesOptions options,
  ) {
    if (key == PreferencesAppearanceStore.key) {
      return Future.error(StateError('appearance disk write rejected'));
    }
    return super.setString(key, value, options);
  }
}

Future<void> withBlockedStartup(
  WidgetTester tester,
  SharedPreferencesAsyncPlatform preferences,
  Future<void> Function() body,
) async {
  final previous = SharedPreferencesAsyncPlatform.instance;
  SharedPreferencesAsyncPlatform.instance = preferences;
  rootBundle.clear();
  final messenger = tester.binding.defaultBinaryMessenger;
  final catalog = Completer<ByteData?>();
  messenger.setMockMessageHandler('flutter/assets', (message) {
    final path = utf8.decode(
      message!.buffer.asUint8List(message.offsetInBytes, message.lengthInBytes),
    );
    if (path == 'assets/library/catalog.json') return catalog.future;
    return messenger.delegate.send('flutter/assets', message);
  });
  try {
    await body();
  } finally {
    await tester.pumpWidget(const SizedBox());
    if (!catalog.isCompleted) catalog.complete(null);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
    messenger.setMockMessageHandler('flutter/assets', null);
    SharedPreferencesAsyncPlatform.instance = previous;
    rootBundle.clear();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real app restores explicit prefs before first frame and preserves editor owners',
    (tester) async {
      await withBlockedStartup(
        tester,
        InMemorySharedPreferencesAsync.withData({
          PreferencesAppearanceStore.key: jsonEncode({
            'mode': 'dark',
            'palette': 'classic',
          }),
          'mbsketch.language': 'en',
        }),
        () async {
          final seed = await PreferencesAppearanceStore().read();
          await tester.pumpWidget(MBSketchApp(initialAppearance: seed));
          final dynamic window = tester.state(find.byType(EditorWindow));
          final context = tester.element(find.byType(EditorWindow));
          final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
          expect(app.themeMode, ThemeMode.dark);
          expect(
            Theme.of(context).scaffoldBackgroundColor,
            const Color(0xff202020),
          );
          expect(window.widget.palette, AppearancePalette.classic);
          final project = window.editor.state.project;
          final editor = window.editor,
              art = window.art,
              audio = window.audio,
              scope = window.playbackScope;
          final beforeUndo = window.editor.canUndo;
          final appearance = context.read<AppearanceCubit>();
          await appearance.setPalette(AppearancePalette.reference);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(
            tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
            ThemeMode.dark,
          );
          expect(
            Theme.of(tester.element(find.byType(EditorWindow)))
                .scaffoldBackgroundColor,
            ReferenceThemeTokens.base,
          );
          expect(
            identical(tester.state(find.byType(EditorWindow)), window),
            isTrue,
          );
          expect(identical(window.editor, editor), isTrue);
          expect(identical(window.art, art), isTrue);
          expect(identical(window.audio, audio), isTrue);
          expect(identical(window.playbackScope, scope), isTrue);
          expect(identical(window.editor.state.project, project), isTrue);
          expect(window.editor.canUndo, beforeUndo);
          await appearance.setMode(ThemeMode.light);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          expect(window.widget.palette, AppearancePalette.reference);
          expect(
            Theme.of(tester.element(find.byType(EditorWindow))).brightness,
            Brightness.light,
          );
          expect(
            await PreferencesAppearanceStore().read(),
            const AppearanceState(mode: ThemeMode.light),
          );
          expect(tester.takeException(), isNull);
        },
      );
    },
  );

  testWidgets(
    'real app preference failure warns honestly and keeps session choice',
    (tester) async {
      await withBlockedStartup(tester, _FailingAppearanceWrites(), () async {
        await tester.pumpWidget(
          const MBSketchApp(
            initialAppearance: AppearanceState(mode: ThemeMode.dark),
          ),
        );
        final window = tester.widget<EditorWindow>(find.byType(EditorWindow));
        window.onPalette!(AppearancePalette.classic);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          tester.widget<EditorWindow>(find.byType(EditorWindow)).palette,
          AppearancePalette.classic,
        );
        expect(
          find.text(
            'Appearance preference was not saved. This session keeps your choice.',
          ),
          findsOneWidget,
        );
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
          ThemeMode.dark,
        );
        expect(tester.takeException(), isNull);
      });
    },
  );
}
