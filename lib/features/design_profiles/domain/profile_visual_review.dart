import 'dart:convert';

import 'profile_visual_contract.dart';
import 'design_profile.dart' show designReferenceLimit;
import '../../../core/generation/contracts/studio_generation_stopped.dart';

/// Two local edits, then an independent repair plan and a second three-image
/// cycle. Every image still requires review; caller spending limits also apply.
const profileFocusedCorrectionLimit = 2;
const profileCorrectionLimit = 5;
const profileReviewRoleLimit = 600;
const profileReviewEvidenceLimit = 2000;
const profileReviewCorrectionLimit = 4000;
const profileReviewFailedMessage =
    'Automatic correction and replanning could not resolve the remaining visual differences. Saved artwork is unchanged.';
const profileReviewProgressMessage =
    'Reviewing the drawing against every design reference…';
const profileCorrectionProgressMessage =
    'Correcting the drawing automatically using the visual review…';
const profileReplanProgressMessage =
    'Replanning the drawing automatically to resolve repeated visual differences…';
const profileReviewUnavailableMessage =
    'Visual review of the design references is unavailable. Saved artwork is unchanged. Use a connection that supports multiple images.';

class ProfileVisualReviewStopped extends StudioGenerationStopped {
  ProfileVisualReviewStopped(this.review) : super(profileReviewFailedMessage);
  final ProfileVisualReview review;
}

final Map<String, dynamic> profileVisualReviewSchema = {
  'type': 'object',
  'additionalProperties': false,
  'required': ['referenceRoles', 'dimensions', 'correction'],
  'properties': {
    'referenceRoles': {
      'type': 'array',
      'minItems': 1,
      'maxItems': designReferenceLimit,
      'items': {
        'type': 'object',
        'additionalProperties': false,
        'required': ['index', 'role', 'traits'],
        'properties': {
          'index': {
            'type': 'integer',
            'minimum': 1,
            'maximum': designReferenceLimit,
          },
          'role': {
            'type': 'string',
            'minLength': 1,
            'maxLength': profileReviewRoleLimit,
          },
          'traits': {
            'type': 'string',
            'minLength': 1,
            'maxLength': profileReviewEvidenceLimit,
          },
        },
      },
    },
    'dimensions': {
      'type': 'object',
      'additionalProperties': false,
      'required': profileReviewDimensions,
      'properties': {
        for (final dimension in profileReviewDimensions)
          dimension: {
            'type': 'object',
            'additionalProperties': false,
            'required': ['matches', 'evidence'],
            'properties': {
              'matches': {'type': 'boolean'},
              'evidence': {
                'type': 'string',
                'minLength': 1,
                'maxLength': profileReviewEvidenceLimit,
              },
            },
          },
      },
    },
    'correction': {'type': 'string', 'maxLength': profileReviewCorrectionLimit},
  },
};

/// Validate provider output independently of transport schema enforcement.
/// Incomplete or palette-only assessments cannot silently approve a candidate.
class ProfileVisualReview {
  ProfileVisualReview._(
    this.matches,
    this.correction,
    Map<String, String> failures,
    Map<String, dynamic> json,
  ) : _json = jsonEncode(json),
      failures = Map.unmodifiable(failures);
  final bool matches;
  final String correction;
  final Map<String, String> failures;
  final String _json;
  Map<String, dynamic> toJson() =>
      Map<String, dynamic>.from(jsonDecode(_json) as Map);

  factory ProfileVisualReview.fromJson(
    Map<String, dynamic> json, {
    required int referenceCount,
  }) {
    Never invalid() =>
        throw const FormatException('Invalid profile visual review');
    bool text(dynamic value, int limit) =>
        value is String && value.trim().isNotEmpty && value.length <= limit;
    final roles = json['referenceRoles'];
    final dimensions = json['dimensions'];
    final correction = json['correction'];
    if (roles is! List ||
        roles.length != referenceCount ||
        referenceCount < 1 ||
        referenceCount > designReferenceLimit ||
        dimensions is! Map ||
        dimensions.length != profileReviewDimensions.length ||
        correction is! String ||
        correction.length > profileReviewCorrectionLimit) {
      invalid();
    }
    final seen = <int>{};
    for (final role in roles) {
      if (role is! Map ||
          role['index'] is! int ||
          role['index'] < 1 ||
          role['index'] > referenceCount ||
          !seen.add(role['index']) ||
          !text(role['role'], profileReviewRoleLimit) ||
          !text(role['traits'], profileReviewEvidenceLimit)) {
        invalid();
      }
    }
    var matches = true;
    final failures = <String, String>{};
    for (final name in profileReviewDimensions) {
      final value = dimensions[name];
      if (value is! Map ||
          value['matches'] is! bool ||
          !text(value['evidence'], profileReviewEvidenceLimit)) {
        invalid();
      }
      matches = matches && value['matches'] as bool;
      if (value['matches'] == false) failures[name] = value['evidence'];
    }
    if (!matches && correction.trim().isEmpty) {
      invalid();
    }
    return ProfileVisualReview._(matches, correction.trim(), failures, json);
  }
}
