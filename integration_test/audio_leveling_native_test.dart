import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:mbsketch/features/appearance/presentation/appearance/appearance_cubit.dart';
import 'package:mbsketch/features/design_system/presentation/theme/mbsketch_themes.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mbsketch/features/editor/domain/document/editor_cubit.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/audio_trim_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/features/audio_leveling/presentation/audio_leveling/audio_leveling_cubit.dart';
import 'package:mbsketch/features/audio_leveling/data/loudness_engine.dart';
import 'package:mbsketch/features/audio_leveling/presentation/audio_leveling/audio_leveling_dialog.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'production FFmpeg leveling and WAV audition preserve one document draft',
    (tester) async {
      final project = DoodleProject.decode(
        await rootBundle.loadString(
          const String.fromEnvironment('AUDIO_LEVELING_QA_ASSET'),
        ),
      );
      final scene = project.scenes.first,
          first = project.scenes.first.audioClips.first;
      final source = project.copyWith(
        scenes: [
          scene.copyWith(
            audioClips: [
              first.copyWith(
                clip: AudioClip.fromJson({
                  ...first.clip.toJson(),
                  'trimEnd': 8,
                }),
              ),
              ...scene.audioClips.skip(1),
            ],
          ),
        ],
      );
      final art = ArtworkStore(), engine = LocalLoudnessEngine();
      final editor = EditorCubit(art, project: source),
          timer = Stopwatch()..start();
      final cubit = AudioLevelingCubit(editor, WaveformRepository(), engine);
      try {
        expect(
          Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID'),
          true,
        );
        final l10n = lookupAppLocalizations(
          Locale(
            const bool.fromEnvironment('AUDIO_LEVELING_QA_AR') ? 'ar' : 'en',
          ),
        );
        String tr(AppString value) => value.resolve(l10n);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(
              const bool.fromEnvironment('AUDIO_LEVELING_QA_AR') ? 'ar' : 'en',
            ),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: MBSketchThemes.build(
              const bool.fromEnvironment('AUDIO_LEVELING_QA_AR')
                  ? Brightness.dark
                  : Brightness.light,
              const bool.fromEnvironment('AUDIO_LEVELING_QA_AR') ? 'ar' : 'en',
              AppearancePalette.reference,
              workspace: true,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => RepaintBoundary(
                      key: const Key('leveling-capture'),
                      child: AudioLevelingDialog(cubit: cubit),
                    ),
                  ),
                  child: Text(tr(AppString.unifyNarrationLoudness)),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text(tr(AppString.unifyNarrationLoudness)));
        await tester.pumpAndSettle();
        final rssBefore = ProcessInfo.currentRss;
        await binding.watchPerformance(() async {
          var done = false;
          final work = cubit.analyze().whenComplete(() => done = true);
          while (!done) {
            await tester.pump();
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
          await work;
          await tester.pump();
        }, reportKey: 'levelingPreparation');
        final prepareMs = timer.elapsedMilliseconds;
        expect(cubit.state.canApply, true, reason: cubit.state.error);
        expect(editor.state.project, same(source));
        final prepared = List.of(cubit.state.results);
        expect(prepared.length, source.scenes.first.audioClips.length);
        expect(prepared.every((r) => r.atTarget), true);
        final row = prepared.first;
        expect(
          row.output.beforeLeveling,
          same(source.scenes.first.audioClips.first.clip),
        );
        // The processed/source payloads are distinct, but document identity is unchanged.
        expect(row.output.beforeLeveling!.data, first.clip.data);
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(const Key('leveling-capture')),
        );
        final image = await boundary.toImage(pixelRatio: 1);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final screenshot = base64Encode(png!.buffer.asUint8List());
        final cached = Stopwatch()..start();
        await cubit.analyze();
        final cachedMs = cached.elapsedMilliseconds;
        await tester.pumpAndSettle();
        final listenAfter = find.text(tr(AppString.listenAfter)).first;
        await tester.ensureVisible(listenAfter);
        await tester.tap(listenAfter);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(tr(AppString.play)));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 500));
        final audition = tester
            .widget<BlocBuilder<AudioTrimCubit, AudioTrimState>>(
              find.byWidgetPredicate(
                (w) => w is BlocBuilder<AudioTrimCubit, AudioTrimState>,
              ),
            )
            .bloc!;
        await binding.watchPerformance(() async {
          // Bound by elapsed time: audio uses a real clock, even under CI load.
          final auditionWindow = Stopwatch()..start();
          while (auditionWindow.elapsed < const Duration(seconds: 2)) {
            await tester.pump();
            await Future<void>.delayed(const Duration(milliseconds: 16));
          }
        }, reportKey: 'leveledAudition');
        expect(audition.state.playing, true);
        expect(audition.state.position, greaterThan(1));
        await audition.pause();
        expect(tester.takeException(), isNull);
        await tester.tap(find.widgetWithText(TextButton, tr(AppString.close)));
        await tester.pumpAndSettle();
        final unchangedBeforeApply = identical(editor.state.project, source);
        expect(unchangedBeforeApply, true);
        final review = find.widgetWithText(
          CheckboxListTile,
          tr(AppString.iReviewedSelectedAudioLevels),
        );
        await Scrollable.ensureVisible(tester.element(review), alignment: .5);
        await tester.pumpAndSettle();
        await tester.tap(review);
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(FilledButton, tr(AppString.apply)),
        );
        await tester.pumpAndSettle();
        expect(find.byType(AudioLevelingDialog), findsNothing);
        final applied = editor.state.project;
        expect(applied, isNot(same(source)));
        for (final result in prepared) {
          expect(
            applied.scenes.first.audioClips
                .firstWhere((a) => a.id == result.entry.audio.id)
                .clip,
            same(result.output),
          );
        }
        editor.undo();
        expect(editor.state.project, same(source));
        editor.redo();
        expect(editor.state.project, same(applied));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        binding.reportData = {
          ...?binding.reportData,
          'prepareMs': prepareMs,
          'cachedPrepareMs': cachedMs,
          'beforeLUFS': row.before.integrated,
          'afterLUFS': row.after.integrated,
          'afterTruePeak': row.after.truePeak,
          'rssBefore': rssBefore,
          'rssAfter': ProcessInfo.currentRss,
          'maxRss': ProcessInfo.maxRss,
          'productionFFmpegKit': true,
          'audioPlayback': true,
          'documentUnchanged': unchangedBeforeApply,
          'preparedClips': prepared.length,
          'appliedThroughUI': true,
          'undoRedo': true,
          'clipMeasurements': [
            for (final result in prepared)
              {
                'beforeLUFS': result.before.integrated,
                'afterLUFS': result.after.integrated,
                'afterTruePeak': result.after.truePeak,
              },
          ],
          'dialogPng': screenshot,
        };
        await tester.pumpWidget(const SizedBox());
      } finally {
        await cubit.close();
        await engine.close();
        await editor.close();
        await art.dispose();
      }
    },
    skip: !const bool.fromEnvironment('AUDIO_LEVELING_QA'),
  );
}
