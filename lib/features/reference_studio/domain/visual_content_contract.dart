/// A subject's name does not establish publication, behaviour or availability.
/// Keep this rule shared by new planning and current rendered-content review;
/// it is deliberately separate from source/region ownership fingerprints.
const directorGroundedVisualContentDirection =
    'Ground visible factual claims in the authoritative narration or explicitly supplied source. A name, URL, '
    'logo or folder alone does not establish publication in a registry, ownership, '
    'affiliation, availability, capabilities, execution results or deployment. '
    'Do not invent those facts from an AI composition brief or another generated '
    'board. A hypothetical registry listing, UI or code example must be visibly '
    'and unambiguously labelled as an illustrative or hypothetical example; '
    'a name alone is not that qualifier. Keep conditional explanations conditional: '
    'do not turn a limitation, or work required without a tool, into an assertion '
    'about normal behaviour when that tool is used. If evidence is absent and '
    'the actual visible example is unqualified, reject rather than infer support.';

// A concise claim and its quotation fit comfortably within this review limit.
const directorVisualClaimMaxLength = 600;
const directorVisualClaimKinds = [
  'illustrative_file_structure',
  'factual',
  'conditional',
];

const directorVisualContentSchema = {
  'type': 'object',
  'additionalProperties': false,
  'required': ['claims', 'noClaimGraphicIds'],
  'properties': {
    'claims': {
      'type': 'array',
      'items': {
        'type': 'object',
        'additionalProperties': false,
        'required': ['graphicId', 'text', 'basis', 'evidence', 'kind'],
        'properties': {
          'graphicId': {'type': 'string'},
          'kind': {'type': 'string', 'enum': directorVisualClaimKinds},
          'text': {'type': 'string', 'maxLength': directorVisualClaimMaxLength},
          'basis': {
            'type': 'string',
            'enum': ['source', 'visible_example', 'unsupported'],
          },
          'evidence': {
            'type': 'string',
            'maxLength': directorVisualClaimMaxLength,
          },
        },
      },
    },
    'noClaimGraphicIds': {
      'type': 'array',
      'items': {'type': 'string'},
    },
  },
};

/// A missing source quote alone is never permission to add an example label.
/// Only an explicitly classified, plausible schematic file structure can use
/// the native qualification route. Publication/capability/conditional claims
/// must remain rejected. Current rendered review still judges the result.
Set<String> directorIllustrativeStructureTargets(
  dynamic content,
  Set<String> ids,
  String authoritativeSource,
) {
  if (!hasValidDirectorVisualClaimLedger(content, ids, authoritativeSource)) {
    return {};
  }
  final targets = <String>{};
  for (final claim in content['claims'] as List) {
    if (!directorVisualClaimKinds.contains(claim['kind'])) return {};
    if (claim['basis'] != 'unsupported') continue;
    final id = claim['graphicId'];
    if (claim['kind'] != 'illustrative_file_structure' ||
        id is! String ||
        !ids.contains(id) ||
        claim['text'] is! String ||
        (claim['text'] as String).trim().isEmpty ||
        (claim['text'] as String).length > directorVisualClaimMaxLength) {
      return {};
    }
    targets.add(id);
  }
  return Set.unmodifiable(targets);
}

/// Verifies coverage and evidence identity, not the model's visual perception or
/// whether a quotation logically entails a claim. Live review must check those.
bool hasGroundedDirectorVisualClaims(
  dynamic content,
  Set<String> ids,
  String authoritativeSource,
) =>
    _validateClaims(content, ids, authoritativeSource, allowUnsupported: false);

/// Protocol/coverage validation for a negative review. This does not approve
/// unsupported claims; it establishes that a structured rejection is coherent.
bool hasValidDirectorVisualClaimLedger(
  dynamic content,
  Set<String> ids,
  String authoritativeSource,
) => _validateClaims(content, ids, authoritativeSource, allowUnsupported: true);

bool _validateClaims(
  dynamic content,
  Set<String> ids,
  String authoritativeSource, {
  required bool allowUnsupported,
}) {
  if (content is! Map ||
      content['claims'] is! List ||
      content['noClaimGraphicIds'] is! List) {
    return false;
  }
  final claims = content['claims'] as List;
  final noClaims = content['noClaimGraphicIds'] as List;
  if (noClaims.any((id) => id is! String || !ids.contains(id)) ||
      noClaims.toSet().length != noClaims.length) {
    return false;
  }
  final covered = noClaims.toSet(), seen = <(String, String)>{};
  String normalize(String text) => text.trim().replaceAll(RegExp(r'\s+'), ' ');
  final narration = normalize(authoritativeSource);
  for (final claim in claims) {
    if (claim is! Map) return false;
    final id = claim['graphicId'], text = claim['text'];
    final evidence = claim['evidence'], basis = claim['basis'];
    if (id is! String ||
        !ids.contains(id) ||
        noClaims.contains(id) ||
        text is! String ||
        text.trim().isEmpty ||
        text.length > directorVisualClaimMaxLength ||
        evidence is! String ||
        evidence.trim().isEmpty ||
        evidence.length > directorVisualClaimMaxLength ||
        (claim.containsKey('kind') &&
            !directorVisualClaimKinds.contains(claim['kind'])) ||
        !seen.add((id, normalize(text)))) {
      return false;
    }
    if (basis == 'source') {
      if (!narration.contains(normalize(evidence))) return false;
    } else if (basis != 'visible_example' &&
        !(allowUnsupported && basis == 'unsupported')) {
      return false;
    }
    covered.add(id);
  }
  return covered.length == ids.length && covered.containsAll(ids);
}
