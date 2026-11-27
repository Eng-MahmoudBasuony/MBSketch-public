import 'director_protocol.dart';

// One before-style frame plus early/middle/final samples. Repairs are bounded
// independently of the general tool limit, so one layout issue cannot consume
// an entire conversation repeatedly generating images of the same board.
const directorMaxReviewFrames = 4;
const directorMaxReviewRepairs = 2;
const directorReviewLimitMessage =
    'Automatic visual review stopped at its limit. Completed edits remain undoable. Review the preview and send a specific follow-up for remaining issues.';

class DirectorReviewBudget {
  int _frames = 0, _repairs = 0;

  Map<String, int> get context => {
    'remainingFrames': directorMaxReviewFrames - _frames,
    'remainingRepairs': directorMaxReviewRepairs - _repairs,
  };

  void accept(DirectorCommand command) {
    if (command.action == 'inspect_frame') {
      if (_frames == directorMaxReviewFrames) {
        throw const FormatException(directorReviewLimitMessage);
      }
      _frames++;
    } else if (_frames > 0 &&
        const [
          'edit_scene',
          'revise_elements',
          'redraw_element',
          'focus_scene',
        ].contains(command.action)) {
      if (_repairs == directorMaxReviewRepairs) {
        throw const FormatException(directorReviewLimitMessage);
      }
      _repairs++;
    }
  }
}
