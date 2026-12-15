import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/main.dart' as entry;
import 'package:mbsketch/features/appearance/data/appearance_store.dart';
import 'package:mbsketch/features/startup/data/startup_sound_preferences.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:mbsketch/features/startup/presentation/startup/startup_view.dart';
import 'package:mbsketch/features/startup/presentation/startup/widgets/startup_illustration.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual entry restores appearance/mute and paints decoded artwork then releases it',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.withData({
            PreferencesAppearanceStore.key: jsonEncode({
              'mode': 'dark',
              'palette': 'classic',
            }),
            StartupSoundPreferences.key: false,
          });
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        SharedPreferencesAsyncPlatform.instance = previous;
      });
      await tester.runAsync(entry.main);
      await tester.pump();
      final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(app.themeMode, ThemeMode.dark);
      final dynamic window = tester.state(find.byType(EditorWindow));
      final editor = window.editor,
          art = window.art,
          project = window.editor.state.project;
      expect(window.widget.palette, AppearancePalette.classic);
      expect(window.intro.state.soundEnabled, false);
      expect(window.startupArtwork.isReady, true);
      expect(find.byType(StartupView), findsOneWidget);
      expect(find.text('New Project'), findsNothing);
      for (var i = 0; i < 300 && !window.ready; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(window.ready, true);
      expect(window.intro.state.transitioned, true);
      // Completion was acknowledged after the full-stroke frame. The
      // destination is allowed to build only on the next frame.
      expect(find.byType(StartupView), findsOneWidget);
      final painting = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(StartupIllustration),
          matching: find.byType(CustomPaint),
        ),
      );
      expect((painting.painter! as StartupIllustrationPainter).clock.value, 1);
      await tester.pump();
      expect(find.byType(StartupView), findsNothing);
      await tester.pump();
      expect(window.startupArtwork.isDisposed, true);
      expect(window.startupArtwork.paper, isNull);
      expect(window.startupArtwork.pencil, isNull);
      expect(window.editor, same(editor));
      expect(window.art, same(art));
      expect(window.editor.state.project, same(project));
      expect(tester.takeException(), isNull);
    },
  );
}
