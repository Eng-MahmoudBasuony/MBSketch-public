import 'dart:convert';
import 'dart:typed_data';

import '../contracts/director_tools.dart';
import '../director_protocol.dart';
import '../director_reference.dart';
import '../director_session.dart';
import '../director_spend.dart';
import '../director_turn_policy.dart';
import 'director_spend_operation.dart';
import 'request_director_command.dart';

const directorProjectChanged =
    'The project changed. Send your request again to use the current project.';

/// One conversation turn. Persist the request before each tool side effect
/// and the result before the next model step. Cancellation stops new work,
/// but a write already in flight must finish before the session can be reused.
final class RunDirectorTurn {
  const RunDirectorTurn({
    required this.tools,
    required this.request,
    required this.spending,
    required this.session,
    required this.append,
    required this.active,
    required this.progress,
  });

  final DirectorTools tools;
  final RequestDirectorCommand request;
  final DirectorSpendOperation? spending;
  final DirectorSession Function() session;
  final Future<void> Function(DirectorMessage) append;
  final bool Function() active;
  final void Function(String) progress;

  /// Returns a policy failure, or null when finished or cancelled.
  Future<String?> call(
    String input, {
    required DirectorIntent intent,
    required DirectorEditScope editScope,
    required List<DirectorReference> references,
    DirectorCommand? initial,
  }) async {
    if (spending case final budget?) {
      await _prepareBudget(budget, input, initial);
    }
    if (!active()) return null;
    final turn = DirectorTurnPolicy(intent);
    await append(DirectorMessage('user', input));
    if (!active()) return null;
    _syncMaterial();
    Uint8List? image;
    if (tools case DirectorReferenceTools provider when references.isNotEmpty) {
      final version = tools.captureVersion();
      image = await provider.currentSceneImage();
      if (!active()) return null;
      _checkVersion(version);
    }

    for (var step = 0; step < directorMaxSteps && active(); step++) {
      final version = tools.captureVersion();
      final command = await request(
        session: session(),
        project: tools.context(),
        remainingSteps: directorMaxSteps - step,
        turn: turn,
        editScope: editScope,
        references: references,
        image: image,
        active: active,
        initial: step == 0 ? initial : null,
      );
      if (command == null || !active()) return null;
      _checkVersion(version);
      await append(DirectorMessage('assistant', command.reply));
      if (!active() || command.action == 'finish') return null;
      final result = await _execute(command, version, turn);
      if (result == null || !active()) return null;
      image = result.image;
      final failure = turn.recordResult(command, result.data);
      if (failure != null) return failure;
      progress('Reviewing the result…');
    }
    return active()
        ? 'The director reached the step limit. Review the project and continue the conversation.'
        : null;
  }

  Future<void> _prepareBudget(
    DirectorSpendOperation budget,
    String input,
    DirectorCommand? initial,
  ) async {
    final provider = tools;
    if (provider is! DirectorSpendContextTools) {
      throw const FormatException(directorSpendUnavailable);
    }
    await budget.prepare(
      input: {
        ...(provider as DirectorSpendContextTools).spendingInput(),
        'request': input,
        'initial': initial?.arguments,
      },
      model: request.model(),
    );
  }

  void _syncMaterial() {
    if (tools case DirectorSourceMaterialTools provider) {
      // A repeated retry must not duplicate source material.
      provider.setSourceMaterial(
        session().promptMessages
            .where((m) => m.role == 'user')
            .map((m) => m.text)
            .toSet()
            .join('\n\n'),
      );
    }
  }

  void _checkVersion(Object version) {
    if (!tools.isCurrent(version)) {
      throw const FormatException(directorProjectChanged);
    }
  }

  Future<DirectorToolResult?> _execute(
    DirectorCommand command,
    Object version,
    DirectorTurnPolicy turn,
  ) async {
    final refusal = turn.authorize(command);
    await append(
      DirectorMessage(
        'tool',
        jsonEncode({
          'requested': command.action,
          'arguments': command.arguments,
        }),
      ),
    );
    if (!active()) return null;
    final result = refusal != null
        ? DirectorToolResult({'ok': false, 'reason': refusal})
        : await tools.execute(command, version, active, progress);
    if (!active()) return null;
    await append(
      DirectorMessage(
        'tool',
        jsonEncode({'action': command.action, 'result': result.data}),
      ),
    );
    return result;
  }
}
