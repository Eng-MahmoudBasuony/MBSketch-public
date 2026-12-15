import 'dart:async';

import '../../domain/director_preparation.dart' show directorPreparationChanged;
import '../../domain/director_project_audio.dart';
import '../../domain/director_protocol.dart';
import '../../domain/director_review_budget.dart';
import '../../domain/director_spend.dart';
import '../../domain/use_cases/run_director_turn.dart';

const directorImageError =
    'Could not attach the image. Use a PNG or JPEG up to 10 MB with a visual model.';

String directorAudioError(Object error) =>
    error is FormatException && error.message == directorProjectAudioChanged
    ? directorProjectAudioChanged
    : 'Could not analyze project narration. Check the selected clips and speech model.';

String directorTurnError(Object error) {
  if (error is FormatException) {
    const messages = [
      ...directorSpendMessages,
      directorPreparationChanged,
      directorProjectChanged,
      directorChangedScopeMessage,
      directorReviewLimitMessage,
    ];
    return messages.contains(error.message)
        ? error.message
        : 'The director returned an invalid operation. Completed edits remain undoable.';
  }
  if (error is TimeoutException) {
    return 'The director response timed out. Completed edits remain undoable. Retry with a specific request; do not recreate completed scenes.';
  }
  return error.toString().replaceFirst('Exception: ', '') ==
          'profileVisionRequired'
      ? 'This AI connection cannot send multiple reference images. Your saved work is unchanged.'
      : 'Could not complete the director request. Completed edits remain undoable.';
}
