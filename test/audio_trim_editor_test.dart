import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/audio_trim_cubit.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_trim_editor.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_waveform.dart';
import 'package:mbsketch/l10n/app_strings.dart';
import 'package:mbsketch/core/rendering/timeline.dart';

class TrimPlayback extends AudioPlayback {
  @override
  Future<void> seek(ProjectPlan plan, double time, bool playing) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const source = SceneAudioClip(
    id: 'voice',
    clip: AudioClip(name: 'source.wav', data: 'AQID', volume: .4),
    start: 3,
    sourceDuration: 10,
  );
  test('trim is nondestructive, validates boundaries and preserves full-end sentinel', () async {
    final playback = AudioPlayback();
    final cubit = AudioTrimCubit(source, playback);
    cubit.bounds(2, 8);
    expect(cubit.valid, isTrue);
    expect(cubit.trimmed.data, same(source.clip.data));
    expect(cubit.trimmed.volume, .4);
    expect(cubit.trimmed.trimStart, 2);
    expect(cubit.trimmed.trimEnd, 8);
    cubit.beginScrub();
    cubit.scrub(5);
    expect(cubit.state.position, 5);
    cubit.bounds(8, 2);
    expect(cubit.valid, isFalse);
    cubit.bounds(-1, 10);
    expect(cubit.valid, isFalse);
    cubit.bounds(0, 11);
    expect(cubit.valid, isFalse);
    cubit.bounds(0, 10);
    expect(cubit.trimmed.trimEnd, 0);
    await cubit.close();
    await playback.dispose();
  });
  for (final language in ['en', 'ar']) {
    for (final size in [const Size(1360, 850), const Size(520, 600)]) {
      testWidgets(
        'trim handles and playhead are independent; save pinned $language $size',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          AudioClip? saved;
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('ar'), Locale('en')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 640,
                    height: size.height * .65,
                    child: AudioTrimEditor(
                      createPlayback: TrimPlayback.new,
                      source: source,
                      waveforms: WaveformRepository(
                        decode: (_) async => Waveform([.1, .8, .1], 10),
                      ),
                      onSave: (v) => saved = v,
                      onCancel: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final range = tester.widget<RangeSlider>(find.byType(RangeSlider));
          range.onChanged!(const RangeValues(2, 8));
          await tester.pumpAndSettle();
          final cursor = tester.widget<Slider>(find.byType(Slider));
          cursor.onChangeStart!(4);
          cursor.onChanged!(4);
          await tester.pumpAndSettle();
          expect(
            tester.widget<RangeSlider>(find.byType(RangeSlider)).values,
            const RangeValues(2, 8),
          );
          expect(tester.widget<Slider>(find.byType(Slider)).value, 4);
          final waveform = tester.getRect(find.byType(AudioWaveform));
          final drag = await tester.startGesture(waveform.center);
          await drag.moveTo(
            Offset(waveform.left + waveform.width * .75, waveform.center.dy),
          );
          await tester.pump();
          expect(
            tester.widget<Slider>(find.byType(Slider)).value,
            closeTo(7.5, .2),
          );
          await drag.cancel();
          final save = find.text(
            language == 'ar' ? arabicStrings['Save trim']! : 'Save trim',
          );
          expect(save.hitTestable(), findsOneWidget);
          await tester.tap(save);
          await tester.pumpAndSettle();
          expect(saved!.trimStart, 2);
          expect(saved!.trimEnd, 8);
          expect(saved!.data, source.clip.data);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
