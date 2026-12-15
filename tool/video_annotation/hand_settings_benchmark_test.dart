import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_settings/domain/project_settings_draft.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/drawing_settings/video_drawing_settings_cubit.dart';

import '../../test/video_annotation/video_ink_plan_test.dart' as fixture;

void main() {
  test('matched imported-hand slider draft preparation benchmark', () async {
    final encoded = base64Encode(
      await File('assets/hands/technical-pen-wheat-right-v1.png').readAsBytes(),
    );
    final original = fixture.fixture();
    final document = VideoDocumentCubit(
      original.copyWith(
        drawingSettings: ProjectSettings(hand: 5, customHand: encoded),
      ),
    );
    final draft = VideoDrawingSettingsCubit(document);
    var previous = document.state.document.drawingSettings;
    List<int> measure(void Function(CustomHandPlacement) operation) {
      final samples = <int>[];
      for (var index = 0; index < 120; index++) {
        final value = CustomHandPlacement(
          tipX: .2,
          tipY: .5,
          scale: .2 + index / 1000,
        );
        final watch = Stopwatch()..start();
        operation(value);
        watch.stop();
        if (index >= 20) samples.add(watch.elapsedMicroseconds);
      }
      return samples..sort();
    }

    final before = measure((value) {
      final next = previous.copyWith(customHandPlacement: value);
      if (!sameProjectSettings(previous, next)) previous = next;
    });
    final after = measure((value) => draft.edit(customHandPlacement: value));
    Map<String, int> describe(List<int> values) => {
      'medianUs': values[values.length ~/ 2],
      'p95Us': values[(values.length * .95).floor()],
      'maxUs': values.last,
    };
    final report = {
      'qualification': 'Matched draft edits on the same 1.8 MB imported PNG. Baseline uses the previous JSON equality path, after uses the production draft. Microbenchmark of preparation only, not physical input latency or Flutter frame/RSS attribution.',
      'encodedBytes': encoded.length,
      'samples': 100,
      'before': describe(before),
      'after': describe(after),
    };
    await File('artifacts/video-annotation/hand-settings-performance.json')
        .writeAsString('${jsonEncode(report)}\n');
    expect(document.state.revision, 0);
    expect(draft.state.customHand, same(encoded));
    await draft.close();
    await document.close();
  });
}
