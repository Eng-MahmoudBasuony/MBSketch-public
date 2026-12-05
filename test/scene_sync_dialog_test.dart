import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:mbsketch/features/scene_sync/data/sync_input_picker.dart';
import 'package:mbsketch/features/scene_sync/domain/sync_input_selection.dart';
import 'package:mbsketch/features/scene_sync/presentation/scene_sync/widgets/scene_sync_cue_card.dart';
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

class _PendingInputs implements SyncInputSelection {
  final selected = Completer<SyncInputFile?>();
  @override
  Future<SyncInputFile?> selectScript() => selected.future;
  @override
  Future<List<SyncInputFile>> selectAudio() async => [];
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets(
    'pending input disables analysis, policy and cue edits without losing preview',
    (tester) async {
      final fixture = SyncFixture(), inputs = _PendingInputs();
      addTearDown(fixture.close);
      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.runAsync(fixture.draft.analyze);
      final preview = fixture.draft.state.preview;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SceneSyncDialog(
              cubit: fixture.draft,
              audio: PreviewAudio(),
              inputs: inputs,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final pending = fixture.draft.importScript(inputs);
      await tester.pump(const Duration(milliseconds: 100));
      expect(fixture.draft.state.inputPending, true);
      expect(fixture.draft.state.preview, same(preview));
      expect(fixture.draft.state.canApplyReviewed, false);
      final controls = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.byIcon(Icons.auto_awesome),
        200,
        scrollable: controls,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithIcon(FilledButton, Icons.auto_awesome),
            )
            .onPressed,
        isNull,
      );
      for (final tile in tester.widgetList<CheckboxListTile>(
        find.byType(CheckboxListTile),
      )) {
        expect(tile.onChanged, isNull);
      }
      final cueKey = ValueKey((
        fixture.draft.state.transcript,
        fixture.draft.state.schedule!.cues.first.id,
      ));
      await tester.scrollUntilVisible(
        find.byKey(cueKey),
        200,
        scrollable: controls,
      );
      expect(find.byType(SceneSyncCueCard), findsWidgets);
      for (final card in tester.widgetList<SceneSyncCueCard>(
        find.byType(SceneSyncCueCard),
      )) {
        expect(card.busy, true);
      }
      inputs.selected.complete(null);
      await pending;
      await tester.pump(const Duration(milliseconds: 100));
      expect(fixture.draft.state.inputPending, false);
      expect(fixture.draft.state.preview, same(preview));
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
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
                inputs: SyncInputPicker(FilePickerMemory()),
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
