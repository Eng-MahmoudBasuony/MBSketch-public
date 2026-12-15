import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../../core/document/domain/custom_hand_placement.dart';
import '../../../../core/document/domain/drawing_hands.dart';
import '../../../project_settings/domain/project_settings_draft.dart';
import '../../domain/sessions/video_document_cubit.dart';

/// Borrows document history. Draft choices neither mutate nor prepare playback.
/// Applying replaces settings only, retaining unrelated intervening edits.
class VideoDrawingSettingsCubit extends Cubit<ProjectSettings> {
  VideoDrawingSettingsCubit(this.owner)
    : original = owner.state.document.drawingSettings,
      documentId = owner.state.document.id,
      super(owner.state.document.drawingSettings);

  final VideoDocumentCubit owner;
  final ProjectSettings original;
  final String documentId;

  void edit({
    int? hand,
    String? customHand,
    CustomHandPlacement? customHandPlacement,
    Entrance? entrance,
    bool? revealRasterImages,
  }) {
    if (hand != null &&
        (hand < 0 ||
            hand >= 6 + additionalHands.length ||
            (hand == 5 && customHand == null && state.customHand == null))) {
      throw ArgumentError('A valid drawing hand is required.');
    }
    final next = state.copyWith(
      hand: hand,
      customHand: customHand,
      customHandPlacement:
          customHandPlacement ??
          (customHand != null && customHand != state.customHand
              ? CustomHandPlacement.legacy
              : state.customHandPlacement),
      entrance: entrance,
      revealRasterImages: revealRasterImages,
    );
    // Only these fields can change in this draft. Avoid serializing a large
    // base64 hand image on every size-slider update.
    if (state.hand != next.hand ||
        state.customHand != next.customHand ||
        state.customHandPlacement != next.customHandPlacement ||
        state.entrance != next.entrance ||
        state.revealRasterImages != next.revealRasterImages) {
      emit(next);
    }
  }

  bool apply() {
    final current = owner.state.document;
    if (owner.isClosed ||
        current.id != documentId ||
        !sameProjectSettings(current.drawingSettings, original)) {
      throw StateError('Drawing settings changed during editing.');
    }
    if (sameProjectSettings(original, state)) return false;
    return owner.commit(current.copyWith(drawingSettings: state));
  }
}
