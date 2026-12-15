import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/app/bootstrap/mbsketch_app.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/appearance/presentation/language/language_cubit.dart';
import 'package:mbsketch/features/editor/presentation/editor_window/editor_app.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  testWidgets(
    'bootstrap preserves editor ownership across locale and theme changes',
    (tester) async {
      final previous = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      final hand = await rootBundle.load('assets/hands/Light-Skin.png');
      rootBundle.clear();
      final gate = Completer<ByteData>();
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMessageHandler('flutter/assets', (message) {
        final path = utf8.decode(
          message!.buffer.asUint8List(
            message.offsetInBytes,
            message.lengthInBytes,
          ),
        );
        if (path == 'assets/hands/Light-Skin.png') return gate.future;
        return messenger.delegate.send('flutter/assets', message);
      });
      try {
        await tester.pumpWidget(
          const MBSketchApp(
            initialAppearance: AppearanceState(mode: ThemeMode.dark),
            initialStartupSoundEnabled: false,
          ),
        );
        final dynamic window = tester.state(find.byType(EditorWindow));
        final context = tester.element(find.byType(EditorWindow));
        final appearance = context.read<AppearanceCubit>();
        final language = context.read<LanguageCubit>();
        final editor = window.editor;
        final artwork = window.art;
        final audio = window.audio;
        final projectStore = window.store;
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
          ThemeMode.dark,
        );
        expect(window.widget.initialStartupSoundEnabled, isFalse);

        await language.setLanguage('ar');
        await tester.pump();
        await tester.pump();
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).locale,
          const Locale('ar'),
        );
        expect(Directionality.of(context), TextDirection.rtl);
        await appearance.setMode(ThemeMode.light);
        await tester.pump();
        expect(
          tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
          ThemeMode.light,
        );
        final dynamic current = tester.state(find.byType(EditorWindow));
        expect(current, same(window));
        expect(current.editor, same(editor));
        expect(current.art, same(artwork));
        expect(current.audio, same(audio));
        expect(current.store, same(projectStore));

        await tester.pumpWidget(const SizedBox());
        gate.complete(hand);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 30)),
        );
        await tester.pump();
        expect(language.isClosed, isTrue);
        expect(appearance.isClosed, isTrue);
        expect(editor.isClosed, isTrue);
        expect(tester.takeException(), isNull);
      } finally {
        await tester.pumpWidget(const SizedBox());
        if (!gate.isCompleted) gate.complete(hand);
        messenger.setMockMessageHandler('flutter/assets', null);
        SharedPreferencesAsyncPlatform.instance = previous;
        rootBundle.clear();
      }
    },
  );
}
