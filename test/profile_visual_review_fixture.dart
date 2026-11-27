import 'package:mbsketch/features/design_profiles/domain/profile_visual_contract.dart';

/// Transport-only fixture. Production never substitutes this for image review.
Map<String, dynamic> passingProfileReview(int referenceCount) => {
  'referenceRoles': [
    for (var i = 1; i <= referenceCount; i++)
      {'index': i, 'role': 'illustration', 'traits': 'Rounded ink contours'},
  ],
  'dimensions': {
    for (final dimension in profileReviewDimensions)
      dimension: {'matches': true, 'evidence': 'Protocol fixture: $dimension'},
  },
  'correction': '',
};
