import 'profile_visual_contract.dart';
import 'profile_visual_review.dart';

const profileRepairBriefLimit = 8000;
const profileRepairPreservationLimit = 10;

final Map<String, dynamic> profileVisualRepairSchema = {
  'type': 'object',
  'additionalProperties': false,
  'required': ['preserve', 'repairs', 'drawingBrief'],
  'properties': {
    'preserve': {
      'type': 'array',
      'maxItems': profileRepairPreservationLimit,
      'items': {
        'type': 'string',
        'minLength': 1,
        'maxLength': profileReviewEvidenceLimit,
      },
    },
    'repairs': {
      'type': 'array',
      'minItems': 1,
      'maxItems': profileReviewDimensions.length,
      'items': {
        'type': 'object',
        'additionalProperties': false,
        'required': ['dimension', 'instruction'],
        'properties': {
          'dimension': {'type': 'string', 'enum': profileReviewDimensions},
          'instruction': {
            'type': 'string',
            'minLength': 1,
            'maxLength': profileReviewCorrectionLimit,
          },
        },
      },
    },
    'drawingBrief': {
      'type': 'string',
      'minLength': 1,
      'maxLength': profileRepairBriefLimit,
    },
  },
};

/// A focused art-direction turn must address every remaining failure rather
/// than repeat an unsuccessful correction or weaken the acceptance criteria.
class ProfileVisualRepairPlan {
  ProfileVisualRepairPlan._(
    this.drawingBrief,
    List<String> preserve,
    Map<String, String> repairs,
  ) : preserve = List.unmodifiable(preserve),
      repairs = Map.unmodifiable(repairs);
  final String drawingBrief;
  final List<String> preserve;
  final Map<String, String> repairs;

  factory ProfileVisualRepairPlan.fromJson(
    Map<String, dynamic> json,
    ProfileVisualReview review,
  ) {
    Never invalid() =>
        throw const FormatException('Invalid profile visual repair plan');
    bool text(dynamic value, int limit) =>
        value is String && value.trim().isNotEmpty && value.length <= limit;
    final brief = json['drawingBrief'],
        preserve = json['preserve'],
        repairs = json['repairs'];
    if (!text(brief, profileRepairBriefLimit) ||
        preserve is! List ||
        preserve.length > profileRepairPreservationLimit ||
        preserve.any((v) => !text(v, profileReviewEvidenceLimit)) ||
        repairs is! List ||
        repairs.isEmpty ||
        repairs.length > profileReviewDimensions.length) {
      invalid();
    }
    final instructions = <String, String>{};
    for (final repair in repairs) {
      if (repair is! Map ||
          !profileReviewDimensions.contains(repair['dimension']) ||
          instructions.containsKey(repair['dimension']) ||
          !text(repair['instruction'], profileReviewCorrectionLimit)) {
        invalid();
      }
      instructions[repair['dimension']] = repair['instruction'];
    }
    if (!review.failures.keys.every(instructions.containsKey)) {
      invalid();
    }
    return ProfileVisualRepairPlan._(
      brief,
      preserve.cast<String>(),
      instructions,
    );
  }

  Map<String, dynamic> toJson() => {
    'preserve': preserve,
    'repairs': [
      for (final entry in repairs.entries)
        {'dimension': entry.key, 'instruction': entry.value},
    ],
    'drawingBrief': drawingBrief,
  };
}

Map<String, dynamic> profileVisualRepairSchemaFor(ProfileVisualReview review) {
  final base = profileVisualRepairSchema;
  final properties = Map<String, dynamic>.from(base['properties']);
  final repairs = Map<String, dynamic>.from(properties['repairs']);
  final item = Map<String, dynamic>.from(repairs['items']);
  final fields = Map<String, dynamic>.from(item['properties']);
  fields['dimension'] = {
    'type': 'string',
    'enum': review.failures.keys.toList(),
  };
  properties['repairs'] = {
    ...repairs,
    'minItems': review.failures.length,
    'maxItems': review.failures.length,
    'items': {...item, 'properties': fields},
  };
  return {...base, 'properties': properties};
}
