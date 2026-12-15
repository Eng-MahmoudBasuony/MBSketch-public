import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/core/document/domain/custom_hand_placement.dart';
import 'package:mbsketch/features/video_annotation/domain/sessions/video_document_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/drawing_settings/video_drawing_settings_cubit.dart';

import 'video_ink_plan_test.dart' as fixture;

void main() {
  test(
    'custom calibration stages, applies once and resets only for a new image',
    () async {
      final owner = VideoDocumentCubit(fixture.fixture());
      final draft = VideoDrawingSettingsCubit(owner);
      final value = CustomHandPlacement(tipX: .3, tipY: .6, scale: .2);
      draft.edit(hand: 5, customHand: 'first', customHandPlacement: value);
      draft.edit(customHand: 'first');
      expect(draft.state.customHandPlacement, value);
      expect(owner.state.revision, 0);
      expect(draft.apply(), isTrue);
      owner.undo();
      expect(
        owner.state.document.drawingSettings.customHandPlacement,
        CustomHandPlacement.legacy,
      );
      owner.redo();
      expect(owner.state.document.drawingSettings.customHandPlacement, value);
      draft.edit(customHand: 'second');
      expect(draft.state.customHandPlacement, CustomHandPlacement.legacy);
      await draft.close();
      await owner.close();
    },
  );
  test('draft applies once, preserves unrelated edits and owns no document resources', () async {
    final original = fixture.fixture();
    final owner = VideoDocumentCubit(original);
    final draft = VideoDrawingSettingsCubit(owner);
    draft.edit(hand: 6);
    draft.edit(entrance: Entrance.fadeIn, revealRasterImages: true);
    expect(owner.state.revision, 0);
    owner.commit(original.copyWith(title: 'Intervening title'));
    expect(draft.apply(), isTrue);
    expect(owner.state.document.title, 'Intervening title');
    expect(owner.state.document.annotations, same(original.annotations));
    expect(owner.state.document.targets, same(original.targets));
    expect(owner.state.document.drawingSettings.hand, 6);
    expect(owner.state.document.drawingSettings.entrance, Entrance.fadeIn);
    owner.undo();
    expect(
      owner.state.document.drawingSettings,
      same(original.drawingSettings),
    );
    expect(owner.state.document.title, 'Intervening title');
    owner.redo();
    expect(owner.state.document.drawingSettings.hand, 6);
    await draft.close();
    expect(owner.isClosed, isFalse);
    await owner.close();
  });

  test(
    'no-op and cancel preserve history; invalid and stale settings reject',
    () async {
      final owner = VideoDocumentCubit(fixture.fixture());
      final draft = VideoDrawingSettingsCubit(owner);
      expect(draft.apply(), isFalse);
      for (final hand in [-1, 5, 100]) {
        expect(() => draft.edit(hand: hand), throwsArgumentError);
      }
      draft.edit(hand: 6);
      owner.commit(
        owner.state.document.copyWith(
          drawingSettings: owner.state.document.drawingSettings.copyWith(
            hand: 4,
          ),
        ),
      );
      expect(draft.apply, throwsStateError);
      expect(owner.state.document.drawingSettings.hand, 4);
      await draft.close();
      await owner.close();
    },
  );
}
