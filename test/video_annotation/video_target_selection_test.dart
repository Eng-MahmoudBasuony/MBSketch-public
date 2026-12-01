
import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/drawing/domain/drawing_stroke.dart';
import 'package:mbsketch/features/video_annotation/presentation/target_selection/video_target_selection_cubit.dart';

import 'video_document_test.dart' as fixture;

DrawingStroke box(Offset a, Offset b) => DrawingStroke(
  tool: DrawingTool.rectangle,
  style: const DrawingStyle(),
  points: [a, b],
);
void main() {
  test('reverse fitted gesture rounds outwards, clips source, and retains target when viewport invalid', () async {
    final draft = VideoTargetSelectionCubit(fixture.source());
    addTearDown(draft.close);
    draft.select(box(const Offset(40.2, 41.3), const Offset(10.2, 11.3)));
    expect(draft.state.target!.toCoordinates(), [10, 11, 31, 31]);
    final target = draft.state.target;
    draft.choose(VideoSelectionArea.viewport);
    draft.select(box(const Offset(50, 50), const Offset(90, 90)));
    expect(draft.state.error, VideoSelectionError.targetOutsideViewport);
    expect(draft.state.target, same(target));
    expect(draft.state.viewport.toCoordinates(), [0, 0, 100, 100]);
    draft.select(box(const Offset(-20, -20), const Offset(150, 150)));
    expect(draft.state.error, isNull);
    expect(draft.state.viewport.toCoordinates(), [0, 0, 100, 100]);
  });
  test(
    'tiny or malformed rectangles never replace a valid selection',
    () async {
      final draft = VideoTargetSelectionCubit(fixture.source());
      addTearDown(draft.close);
      draft.select(box(const Offset(10, 10), const Offset(30, 30)));
      final selected = draft.state.target;
      draft.select(box(const Offset(15, 15), const Offset(16, 16)));
      expect(draft.state.error, VideoSelectionError.tooSmall);
      expect(draft.state.target, same(selected));
      expect(
        () => draft.select(
          box(const Offset(double.nan, 1), const Offset(20, 20)),
        ),
        throwsArgumentError,
      );
      expect(draft.state.target, same(selected));
    },
  );
}
