import 'package:flutter_test/flutter_test.dart';
import 'package:mbsketch/features/video_director/domain/director_protocol.dart';
import 'package:mbsketch/features/video_director/domain/director_review_budget.dart';
import 'package:mbsketch/features/video_director/domain/director_turn_policy.dart';

void main() {
  test(
    'discussion permits inspections without charging rejected edits as repairs',
    () {
      final turn = DirectorTurnPolicy(DirectorIntent.discuss);
      expect(turn.authorize(DirectorCommand('', 'inspect_frame', {})), isNull);
      expect(
        turn.authorize(DirectorCommand('', 'inspect_scene_timing', {})),
        isNull,
      );
      for (final action in directorActions) {
        if (const {
          'finish',
          'inspect_frame',
          'inspect_scene_timing',
        }.contains(action)) {
          continue;
        }
        expect(
          turn.authorize(DirectorCommand('', action, {})),
          startsWith('discussion_mode_is_read_only'),
          reason: action,
        );
      }
      expect(turn.reviewContext, {
        'remainingFrames': directorMaxReviewFrames - 1,
        'remainingRepairs': directorMaxReviewRepairs,
      });
    },
  );

  test(
    'only a successful automatic rebuild locks camera changes for this turn',
    () {
      final turn = DirectorTurnPolicy(DirectorIntent.produce);
      final automatic = DirectorCommand('', 'direct_video', {});
      final focus = DirectorCommand('', 'focus_scene', {});
      expect(turn.recordResult(automatic, {'ok': true}), isNull);
      expect(turn.authorize(focus), isNull);
      expect(
        turn.recordResult(automatic, {'ok': true, 'timelineRebuilt': true}),
        isNull,
      );
      expect(turn.authorize(focus), isNotNull);
      expect(
        turn.authorize(DirectorCommand('', 'edit_scene', {'camera': {}})),
        isNotNull,
      );
      expect(
        turn.authorize(DirectorCommand('', 'edit_scene', {'name': 'Title'})),
        isNull,
      );
      expect(
        DirectorTurnPolicy(DirectorIntent.produce).authorize(focus),
        isNull,
      );
    },
  );

  test('automatic failures are terminal and expose only recognized causes', () {
    final turn = DirectorTurnPolicy(DirectorIntent.produce);
    final command = DirectorCommand('', 'direct_video', {});
    expect(
      turn.recordResult(command, {
        'ok': false,
        'reason': directorSeparationRejected,
      }),
      directorSeparationRejected,
    );
    expect(
      turn.recordResult(command, {'ok': false, 'reason': 'raw service error'}),
      directorAutomaticFailedMessage,
    );
    expect(
      turn.recordResult(DirectorCommand('', 'inspect_frame', {}), {
        'ok': false,
      }),
      isNull,
    );
  });
}
