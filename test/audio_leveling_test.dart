import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/editor/application/editor_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/features/audio_leveling/domain/audio_leveling.dart';
import 'package:mbsketch/features/audio_leveling/application/audio_leveling_cubit.dart';
import 'package:mbsketch/features/audio_leveling/data/loudness_engine.dart';
import 'package:mbsketch/features/audio_leveling/presentation/audio_leveling/audio_leveling_dialog.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/l10n/app_strings.dart';

import 'support/async_test_driver.dart';

class TestEngine implements LoudnessEngine {
  int measurements = 0, renders = 0;
  double verificationError = 0;
  Completer<void>? gate;
  @override
  Future<LoudnessMeasurement> measure(SceneAudioClip audio) async {
    measurements++;
    if (audio.clip.volume == 0 || audio.clip.data == 'silent') {
      return const LoudnessMeasurement();
    }
    final target = double.tryParse(
      audio.clip.data.replaceFirst('leveled:', ''),
    );
    return LoudnessMeasurement(
      integrated: target == null
          ? switch (audio.clip.data) {
              'loud' => -12,
              'quiet' => -25,
              _ => -16,
            }
          : target + verificationError,
      truePeak: -2,
      range: 4,
      threshold: -30,
    );
  }

  @override
  Future<AudioClip> render(
    SceneAudioClip audio,
    double target,
    LoudnessMeasurement measured,
  ) async {
    renders++;
    await gate?.future;
    return AudioClip(
      name: audio.clip.name,
      data: 'leveled:$target',
      trimStart: audio.clip.trimStart,
      trimEnd: audio.clip.trimEnd,
      drawingOnly: audio.clip.drawingOnly,
      beforeLeveling: audio.clip.beforeLeveling ?? audio.clip,
    );
  }

  @override
  Future<void> cancel() async {}
  @override
  Future<void> close() async {}
}

DoodleProject sourceProject() => DoodleProject(
  title: 'source',
  music: const AudioClip(name: 'pencil', data: 'music'),
  scenes: [
    for (final data in ['loud', 'quiet', 'matched', 'silent'])
      Scene(
        id: data,
        name: data,
        graphics: [
          Graphic(id: 'graphic-$data', x: 20, y: 30, width: 100, height: 40),
        ],
        holdDuration: 2,
        sourceJson: const {'manual': 'preserved'},
        audioClips: [
          SceneAudioClip(
            id: 'voice',
            clip: AudioClip(
              name: '$data.m4a',
              data: data,
              trimStart: .25,
              trimEnd: 3.5,
            ),
            start: 1,
            sourceDuration: 4,
          ),
        ],
      ),
  ],
);

class Fixture {
  Fixture() {
    editor = EditorCubit(art, project: sourceProject());
    cubit = AudioLevelingCubit(editor, WaveformRepository(), engine);
  }
  final art = ArtworkStore();
  final engine = TestEngine();
  late final EditorCubit editor;
  late final AudioLevelingCubit cubit;
  Future<void> close() async {
    if (!cubit.isClosed) await cubit.close();
    await engine.close();
    await editor.close();
    await art.dispose();
  }
}

void main() {
  test('whole-project selected loudness raises quiet, reduces loud, retains matched/silent, commits once and roundtrips backup', () async {
    final f = Fixture();
    addTearDown(f.close);
    final original = f.editor.state.project;
    await f.cubit.analyze();
    expect(f.cubit.state.canApply, true);
    expect(f.engine.renders, 2);
    expect(f.editor.state.project, same(original));
    expect(f.editor.canUndo, false);
    final calls = f.engine.measurements;
    await f.cubit.analyze();
    expect(f.engine.measurements, calls);
    expect(f.engine.renders, 2);
    expect(f.cubit.apply(), true);
    final applied = f.editor.state.project;
    expect(applied.music, same(original.music));
    for (var i = 0; i < 4; i++) {
      final old = original.scenes[i], next = applied.scenes[i];
      expect(next.graphics.single, same(old.graphics.single));
      expect(next.holdDuration, old.holdDuration);
      expect(next.sourceJson, same(old.sourceJson));
      expect(next.audioClips.single.id, 'voice');
      expect(next.audioClips.single.start, 1);
      expect(next.audioClips.single.clip.trimStart, .25);
      expect(next.audioClips.single.clip.trimEnd, 3.5);
      expect(next.audioClips.single.sourceDuration, 4);
      if (i < 2) {
        expect(
          next.audioClips.single.clip.beforeLeveling,
          same(old.audioClips.single.clip),
        );
      } else {
        expect(next, same(old));
      }
    }
    final reopened = DoodleProject.decode(applied.encode());
    expect(
      reopened.scenes.first.audioClips.single.clip.beforeLeveling!.data,
      'loud',
    );
    f.editor.undo();
    await f.editor.rebuild();
    expect(f.editor.state.project, same(original));
    expect(f.editor.canUndo, false);
    f.editor.redo();
    await f.editor.rebuild();
    expect(f.editor.state.project, same(applied));
  });
  test('reference can be outside selected scope; matched selected clip makes no history', () async {
    final f = Fixture();
    addTearDown(f.close);
    f.cubit.selectAll(false);
    f.cubit.select(('matched', 'voice'), true);
    f.cubit.reference(('matched', 'voice'));
    await f.cubit.analyze();
    expect(f.engine.renders, 0);
    expect(f.cubit.apply(), true);
    expect(f.editor.canUndo, false);
    f.cubit.selectAll(false);
    f.cubit.select(('quiet', 'voice'), true);
    f.cubit.reference(('loud', 'voice'));
    await f.cubit.analyze();
    expect(f.cubit.state.target, -12);
    expect(f.cubit.apply(), true);
    expect(
      f.editor.state.project.scenes.first,
      same(f.cubit.source.scenes.first),
    );
  });
  test(
    'verification conflicts and invalid numeric buffers never commit',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      f.engine.verificationError = 1;
      await f.cubit.analyze();
      expect(f.cubit.state.canApply, false);
      expect(f.cubit.apply(), false);
      expect(f.editor.canUndo, false);
      f.cubit.validity(false);
      await f.cubit.analyze();
      expect(f.cubit.state.inputValid, false);
      expect(validNarrationTarget(double.nan), false);
      expect(validNarrationTarget(-8), false);
    },
  );
  test(
    'late cancelled results and stale source never overwrite input or document',
    () async {
      final f = Fixture();
      addTearDown(f.close);
      f.engine.gate = Completer<void>();
      final pending = f.cubit.analyze();
      while (f.engine.renders == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      f.cubit.target(-20);
      f.engine.gate!.complete();
      await pending;
      expect(f.cubit.state.target, -20);
      expect(f.cubit.state.results, isEmpty);
      expect(f.editor.canUndo, false);
      await f.cubit.analyze();
      f.editor.change(f.editor.state.project.copyWith(title: 'intervening'));
      expect(f.cubit.apply(), false);
      expect(f.editor.state.project.title, 'intervening');
    },
  );
  test('repeated leveling retains one original source; corrupt commits are rejected', () async {
    final f = Fixture();
    addTearDown(f.close);
    await f.cubit.analyze();
    expect(f.cubit.apply(), true);
    await f.cubit.close();
    final second = AudioLevelingCubit(f.editor, WaveformRepository(), f.engine);
    addTearDown(second.close);
    second.target(-20);
    await second.analyze();
    expect(second.apply(), true);
    final clip = f.editor.state.project.scenes.first.audioClips.single.clip;
    expect(clip.beforeLeveling!.data, 'loud');
    expect(clip.beforeLeveling!.beforeLeveling, isNull);
    final row = second.state.results.first;
    expect(
      () => leveledNarrationProject(second.source, [row, row]),
      throwsFormatException,
    );
  });
  for (final size in [
    const Size(390, 700),
    const Size(900, 700),
    const Size(390, 560),
  ]) {
    for (final arabic in [false, true]) {
      testWidgets('leveling dialog remains usable $size Arabic=$arabic', (
        tester,
      ) async {
        final f = Fixture();
        addTearDown(() => pumpPendingOperation(tester, f.close()));
        await tester.runAsync(f.cubit.analyze);
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(arabic ? 'ar' : 'en'),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: ThemeData(
              brightness: arabic ? Brightness.dark : Brightness.light,
            ),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(size.height < 700 ? 1.3 : 1),
              ),
              child: child!,
            ),
            home: Scaffold(body: AudioLevelingDialog(cubit: f.cubit)),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        if (size.height >= 700) {
          expect(find.byIcon(Icons.equalizer), findsOneWidget);
        }
        String tr(String key) => arabic ? arabicStrings[key]! : key;
        final apply = find.widgetWithText(FilledButton, tr('Apply'));
        Future<void> showFooter() async {
          if (size.height < 700) {
            await tester.scrollUntilVisible(
              apply,
              300,
              scrollable: find
                  .descendant(
                    of: find.byType(CustomScrollView).last,
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
          }
        }

        await showFooter();
        expect(tester.widget<FilledButton>(apply).onPressed, isNull);
        expect(
          find.text(
            tr('Listen to the comparison, then confirm your review to apply.'),
          ),
          findsOneWidget,
        );
        final review = find.widgetWithText(
          CheckboxListTile,
          tr('I reviewed the selected audio levels.'),
        );
        await tester.scrollUntilVisible(
          review,
          250,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView).last,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await Scrollable.ensureVisible(tester.element(review), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(review);
        await tester.pumpAndSettle();
        await showFooter();
        expect(tester.widget<FilledButton>(apply).onPressed, isNotNull);
        expect(f.editor.state.project, same(f.cubit.source));
        // Changing scope invalidates prepared results and review; partial selection is visible.
        f.cubit.select(f.cubit.entries.first.key, false);
        await tester.pumpAndSettle();
        await showFooter();
        expect(tester.widget<FilledButton>(apply).onPressed, isNull);
        final all = find.widgetWithText(
          CheckboxListTile,
          tr('Select all narration clips'),
        );
        await tester.scrollUntilVisible(
          all,
          -300,
          scrollable: find
              .descendant(
                of: find.byType(CustomScrollView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(tester.widget<CheckboxListTile>(all).value, isNull);
        f.cubit.selectAll(false);
        await tester.pumpAndSettle();
        await showFooter();
        expect(
          find.text(tr('Select at least one recording to continue.')),
          findsOneWidget,
        );
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithIcon(FilledButton, Icons.equalizer),
              )
              .onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  for (final arabic in [false, true]) {
    testWidgets('target buffer and focus survive pane changes Arabic=$arabic', (
      tester,
    ) async {
      final f = Fixture();
      addTearDown(() => pumpPendingOperation(tester, f.close()));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(900, 700));
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(arabic ? 'ar' : 'en'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(body: AudioLevelingDialog(cubit: f.cubit)),
        ),
      );
      final field = find.byType(TextFormField);
      await tester.enterText(field, '-');
      await tester.pumpAndSettle();
      for (final size in [
        const Size(390, 700),
        const Size(900, 700),
        const Size(390, 560),
      ]) {
        await tester.binding.setSurfaceSize(size);
        await tester.pumpAndSettle();
        final edit = tester.widget<EditableText>(find.byType(EditableText));
        expect(edit.controller.text, '-');
        expect(edit.focusNode.hasFocus, true);
        expect(f.cubit.state.inputValid, false);
        expect(tester.takeException(), isNull);
      }
      await tester.enterText(field, '-18');
      await tester.pumpAndSettle();
      expect(f.cubit.state.target, -18);
      expect(f.cubit.state.inputValid, true);
      expect(f.editor.state.project, same(f.cubit.source));
      await tester.pumpWidget(const SizedBox());
    });
  }
  for (final action in ['cancel', 'apply', 'noop']) {
    testWidgets('review route $action preserves document/history contract', (
      tester,
    ) async {
      final f = Fixture();
      addTearDown(() => pumpPendingOperation(tester, f.close()));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.binding.setSurfaceSize(const Size(900, 700));
      final original = f.editor.state.project;
      final revision = f.editor.state.revision;
      if (action == 'noop') {
        f.cubit.selectAll(false);
        f.cubit.select(
          f.cubit.entries.firstWhere((e) => e.sceneName == 'matched').key,
          true,
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => AudioLevelingDialog(cubit: f.cubit),
                ),
                child: const Text('Open review'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open review'));
      await tester.pumpAndSettle();
      await (() async {
        await tester.tap(find.byIcon(Icons.equalizer));
        final deadline = Stopwatch()..start();
        while (f.cubit.state.busy &&
            deadline.elapsed < const Duration(seconds: 2)) {
          await pumpRealIoFrame(tester);
        }
      })();
      await tester.pumpAndSettle();
      expect(f.cubit.state.canApply, true, reason: f.cubit.state.error);
      expect(f.editor.state.project, same(original));
      if (action != 'cancel') {
        final review = find.widgetWithText(
          CheckboxListTile,
          'I reviewed the selected audio levels.',
        );
        await Scrollable.ensureVisible(tester.element(review), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(review);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Apply'));
      } else {
        await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      }
      await tester.pumpAndSettle();
      expect(find.byType(AudioLevelingDialog), findsNothing);
      if (action == 'apply') {
        final applied = f.editor.state.project;
        expect(applied, isNot(same(original)));
        final reopened = DoodleProject.decode(applied.encode());
        expect(
          reopened.scenes.first.audioClips.first.clip.beforeLeveling!.data,
          'loud',
        );
        await tester.runAsync(() async {
          f.editor.undo();
          expect(f.editor.state.project, same(original));
          f.editor.redo();
          expect(f.editor.state.project, same(applied));
        });
      } else {
        expect(f.editor.state.project, same(original));
        expect(f.editor.state.revision, revision);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
