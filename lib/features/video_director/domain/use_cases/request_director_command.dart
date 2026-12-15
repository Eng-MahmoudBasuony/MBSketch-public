import 'dart:convert';
import 'dart:typed_data';

import '../../../../core/generation/contracts/studio_ai.dart';
import '../../../design_profiles/domain/design_profile.dart';
import '../../../design_profiles/domain/generation/profile_ai_generation.dart';
import '../director_images.dart';
import '../director_protocol.dart';
import '../director_reference.dart';
import '../director_session.dart';
import '../director_turn_policy.dart';

/// Prepares one bounded model request. The caller retains ownership of the
/// connection and checks project version before applying any returned command.
class RequestDirectorCommand {
  const RequestDirectorCommand({
    required this.ai,
    required this.model,
    required this.effort,
  });

  final StudioAi ai;
  final String Function() model, effort;

  /// Null indicates that the caller cancelled or superseded the turn.
  Future<DirectorCommand?> call({
    required DirectorSession session,
    required Map<String, dynamic> project,
    required int remainingSteps,
    required DirectorTurnPolicy turn,
    required DirectorEditScope editScope,
    required List<DirectorReference> references,
    required Uint8List? image,
    required bool Function() active,
    DirectorCommand? initial,
  }) async {
    final profile = session.profile;
    final prompt = jsonEncode({
      if (profile != null)
        'designProfile': {
          'name': profile.name,
          // Embedded fonts belong to local native text rendering.
          'design': {'style': profile.design.style},
          'contract': 'Apply the selected style only to new or explicitly requested artwork. Preserve unrelated artwork, manual edits, timing and audio.',
          'contextImageOrder': 'Style references first, then the optional current-frame/target contact sheet.',
        },
      'conversation': session.promptMessages.map((m) => m.toJson()).toList(),
      'project': project,
      'remainingSteps': remainingSteps,
      'reviewBudget': turn.reviewContext,
      'mode': turn.intent.name,
      'editScope': editScope.name,
      'imagePanelsTopToBottom': [
        if (image != null) 'current rendered project frame',
        for (final r in references) '${r.role.name}: ${r.name}',
      ],
      'referenceImagesTemporary': references.isNotEmpty,
    });
    final visual = await const DirectorImages().context(
      frame: image,
      references: references,
    );
    if (!active()) return null;
    if (initial != null) return initial;

    final response = await _generate(profile, prompt, visual);
    if (!active()) return null;
    return DirectorCommand.parse(response);
  }

  Future<Map<String, dynamic>> _generate(
    DesignProfile? profile,
    String prompt,
    Uint8List? visual,
  ) {
    if (profile != null) {
      return generateProfileJson(
        ai,
        profile: profile,
        instructions: directorInstructions,
        prompt: prompt,
        schema: directorSchema,
        model: model(),
        effort: effort(),
        contextImages: [?visual],
      );
    }
    if (visual != null && ai is VisualStudioAi) {
      return (ai as VisualStudioAi).generateVisual(
        instructions: directorInstructions,
        prompt: prompt,
        schema: directorSchema,
        model: model(),
        image: visual,
      );
    }
    return ai.generate(
      instructions: directorInstructions,
      prompt: prompt,
      schema: directorSchema,
      model: model(),
      effort: effort(),
    );
  }
}
