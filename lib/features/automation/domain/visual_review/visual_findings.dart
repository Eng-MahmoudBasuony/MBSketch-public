import '../drawing_style.dart';
import 'frame_selection.dart';

const findingCodes = [
  'framing',
  'spacing',
  'occlusion',
  'arrow',
  'handMotion',
  'typography',
  'drawing',
  'continuity',
  'storytelling',
  'hierarchy',
  'style',
];

/// The assistant may reference only evidence returned to this session.
/// Explanations are display data. They never become edit instructions.
List<Map<String, dynamic>> validateFindings(
  ReviewFrames source,
  Set<int> seen,
  Object? frames,
  Object? issues,
) {
  const invalid = EditFailure('INVALID_VISUAL_REVIEW');
  if (frames is! List ||
      frames.isEmpty ||
      frames.length > 128 ||
      frames.any((n) => n is! int || !seen.contains(n)) ||
      issues is! List ||
      issues.length > 24) {
    throw invalid;
  }
  final result = <Map<String, dynamic>>[];
  for (final issue in issues) {
    if (issue is! Map ||
        issue.keys.any(
          (k) => !const {
            'frame',
            'layer',
            'otherLayer',
            'code',
            'reason',
          }.contains(k),
        )) {
      throw invalid;
    }
    final frame = issue['frame'],
        reason = issue['reason'],
        code = issue['code'];
    if (frame is! int ||
        !frames.contains(frame) ||
        reason is! String ||
        reason.trim().isEmpty ||
        reason.length > 240 ||
        !findingCodes.contains(code)) {
      throw invalid;
    }
    final info = source.describe(frame);
    final layers = info['layers'] as List;
    bool valid(Object? n) => n is int && layers.any((l) => l['layer'] == n);
    if (!valid(issue['layer']) ||
        issue.containsKey('otherLayer') &&
            (!valid(issue['otherLayer']) ||
                issue['layer'] == issue['otherLayer'])) {
      throw invalid;
    }
    result.add({
      ...Map<String, dynamic>.from(issue),
      'seconds': info['seconds'],
      'scene': info['scene'],
    });
  }
  return result;
}
