import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:mbsketch/features/scene_sync/presentation/scene_sync/scene_sync_dialog.dart';

import 'scene_sync_cubit_test.dart' show SyncFixture;

import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class PreviewAudio extends AudioPlayback {
  int disposals = 0;
  @override
  Future<void> pause() async {}
  @override
  Future<void> seek(ProjectPlan plan, double time, bool playing) async {}
  @override
  Future<void> updateNarration(ProjectPlan plan, double time) async {}
  @override
  void updateDrawingGain(double time) {}
  @override
  Future<void> dispose() async {
    disposals++;
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  for (final ar in [false, true]) {
    for (final width in [390.0, 1440.0]) {
      testWidgets('prepared synchronization dialog fits $width, Arabic=$ar', (
        tester,
      ) async {
        final f = SyncFixture(), audio = PreviewAudio();
        addTearDown(f.close);
        await tester.binding.setSurfaceSize(Size(width, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.runAsync(f.draft.analyze);
        expect(f.draft.state.canApply, true);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(ar ? 'ar' : 'en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              brightness: ar ? Brightness.dark : Brightness.light,
            ),
            home: Scaffold(
              body: SceneSyncDialog(
                cubit: f.draft,
                audio: audio,
                picker: FilePickerMemory(),
              ),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(
            ar
                ? 'مزامنة المشهد مع التعليق الصوتي'
                : 'Synchronize scene with narration',
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        expect(f.linker.calls, 1);
        expect(f.editor.canUndo, false);
        await tester.pumpWidget(const SizedBox());
        expect(audio.disposals, 0);
      });
    }
  }
}
