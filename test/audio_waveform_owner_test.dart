import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/media/application/waveform_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/audio_timeline.dart';
import 'package:mbsketch/core/rendering/waveform.dart';
import 'package:mbsketch/features/scene_audio/presentation/audio_editor/widgets/audio_waveform.dart';

void main() {
  testWidgets(
    'replacing waveform owner rejects its late result for the same audio',
    (tester) async {
      final oldResult = Completer<Waveform>();
      var newLoads = 0;
      final oldOwner = WaveformRepository(decode: (_) => oldResult.future);
      final newOwner = WaveformRepository(
        decode: (_) async {
          newLoads++;
          return Waveform([.7], 2);
        },
      );
      const region = AudioRegion(
        AudioClip(name: 'same', data: 'same-audio'),
        start: 0,
        duration: 1,
      );
      Widget view(WaveformRepository repository) => MaterialApp(
        home: SizedBox(
          width: 300,
          height: 60,
          child: AudioWaveform(repository: repository, region: region),
        ),
      );
      await tester.pumpWidget(view(oldOwner));
      final finder = find.byWidgetPredicate(
        (widget) => widget is BlocBuilder<WaveformCubit, WaveformState>,
      );
      WaveformCubit current() => tester
          .widget<BlocBuilder<WaveformCubit, WaveformState>>(finder)
          .bloc!;
      final previous = current();
      await tester.pumpWidget(view(newOwner));
      await tester.pump();
      expect(previous.isClosed, true);
      expect(newLoads, 1);
      expect(current().state.waveform!.duration, 2);
      oldResult.complete(Waveform([.1], 1));
      await tester.pump();
      expect(current().state.waveform!.duration, 2);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );
}
