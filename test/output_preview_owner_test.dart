import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/generation/contracts/studio_ai.dart';
import 'package:mbsketch/core/rendering/timeline.dart';
import 'package:mbsketch/features/output_variants/presentation/output_editor/output_draft_cubit.dart';
import 'package:mbsketch/features/output_variants/presentation/output_editor/output_preview_cubit.dart';

class _Ai extends Fake implements StudioAi {
  @override
  Future<void> cancel() async {}
}

void main() {
  test(
    'draft plans once per identity and resets review without planning in build',
    () async {
      final draft = OutputDraftCubit(
        source: DoodleProject(scenes: [Scene()]),
        ai: _Ai(),
        snapshot: (_) async => Uint8List(0),
      );
      final plans = <Completer<ProjectPlan>>[];
      final preview = OutputPreviewCubit(draft, (_) {
        final plan = Completer<ProjectPlan>();
        plans.add(plan);
        return plan.future;
      });
      draft.fit(1080, 1920);
      await Future<void>.delayed(Duration.zero);
      expect(plans.length, 1);
      final first = preview.state;
      preview.review(true);
      expect(preview.state.reviewed, isTrue);
      expect(preview.state.plan, same(first.plan));
      draft.load(draft.state.draft!);
      await Future<void>.delayed(Duration.zero);
      expect(plans.length, 1);
      draft.fit(1080, 1080);
      await Future<void>.delayed(Duration.zero);
      expect(plans.length, 2);
      expect(preview.state.reviewed, isFalse);
      final current = preview.state;
      plans.first.completeError(StateError('Superseded preview'));
      await Future<void>.delayed(Duration.zero);
      expect(preview.state, same(current));
      await preview.close();
      draft.reset();
      plans.last.completeError(StateError('Closed preview'));
      await Future<void>.delayed(Duration.zero);
      expect(preview.state, same(current));
      await draft.close();
    },
  );
}
