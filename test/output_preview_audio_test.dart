import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/features/segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';

class _BorrowedAudio extends AudioPlayback {
  final gate = Completer<void>();
  int seeks = 0, pauses = 0, disposals = 0;
  @override
  Future<void> seek(ProjectPlan plan, double time, bool playing) {
    seeks++;
    return playing ? gate.future : Future.value();
  }

  @override
  Future<void> pause() async {
    pauses++;
  }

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
  testWidgets(
    'unmount during delayed audio seek cannot restart playback or dispose borrowed audio',
    (tester) async {
      final art = ArtworkStore(), audio = _BorrowedAudio();
      final project = DoodleProject(
        scenes: [
          Scene(
            graphics: [
              Graphic(
                svg: '<svg width="10" height="10"><path d="M1 1L9 9" stroke="black"/></svg>',
                duration: 2,
              ),
            ],
          ),
        ],
      );
      final plan = await ProjectPlan.build(project, art);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 600,
              child: ProjectPlanPreview(
                plan: Future.value(plan),
                artworks: art,
                audio: audio,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.play_arrow));
      await tester.pump();
      expect(audio.seeks, 1);
      expect(find.byIcon(Icons.pause), findsNothing);
      await tester.pumpWidget(const SizedBox());
      audio.gate.complete();
      await tester.pump();
      expect(audio.pauses, greaterThanOrEqualTo(1));
      expect(audio.disposals, 0);
      expect(tester.takeException(), isNull);
      await art.dispose();
    },
  );
}
