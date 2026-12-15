import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/output_variant.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/media/audio_playback.dart';
import 'package:mbsketch/core/rendering/artwork.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/output_variants/presentation/output_editor/widgets/output_preview_panel.dart';

class _PendingPause extends AudioPlayback {
  final gate = Completer<void>();
  int pauses = 0, disposals = 0;
  @override
  Future<void> pause() {
    pauses++;
    return gate.future;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }
}

void main() {
  testWidgets(
    'duplicate expand requests pause once and cannot reopen a closed panel',
    (tester) async {
      final art = ArtworkStore();
      addTearDown(art.dispose);
      final audio = _PendingPause();
      final project = DoodleProject(scenes: [Scene(holdDuration: 2)]);
      final plan = await ProjectPlan.build(project, art);
      final variant = OutputVariant(
        id: 'qa',
        name: 'qa',
        width: 1080,
        height: 1920,
        sourceRevision: 'qa',
        scenes: [],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OutputPreviewPanel(
              scenes: project.scenes,
              sourcePlan: plan,
              variant: variant,
              plan: Future.value(plan),
              art: art,
              audio: audio,
              selectedScene: null,
              onSelect: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byIcon(Icons.fullscreen));
      await tester.tap(find.byIcon(Icons.fullscreen));
      expect(audio.pauses, 1);
      await tester.pumpWidget(const SizedBox());
      audio.gate.complete();
      await tester.pump();
      expect(audio.disposals, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
