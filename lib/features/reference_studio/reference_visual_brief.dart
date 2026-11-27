/// Shared by planning, whole-board generation and selected-element revisions.
/// Describes teaching intent and clean element backgrounds without fixing a topic.
const transparentElementBrief =
    'Prepare isolated artwork with a transparent exterior background when supported; '
    'otherwise use pure white, untextured space outside the subjects. '
    'Keep paper grain, pencil texture and hatching inside the illustrated subjects only. '
    'Preserve intentional white fills inside screens, pages, eyes and clothing. '
    'Keep subjects complete with clear closed silhouettes and generous empty gutters; '
    'do not add a full-board paper rectangle, checkerboard pattern or backdrop shadow. '
    'Retain meaningful shading and coloured highlights within each element.';

const explanatoryVisualBrief =
    'Design for explanatory detail, not decorative density. Identify what the '
    'viewer should understand from this passage, then choose a suitable visual '
    'structure: a worked example, process, comparison, components, relationship, '
    'or cause and effect. Every visible group must explain a specific idea in '
    'the narration. Where useful, show the participants, what happens between '
    'them, and the result; do not force a workflow onto a static concept. '
    'Include functional internal details from the actual subject, not empty '
    'boxes, generic folders, placeholder screens, repeated symbols or unrelated '
    'decoration. Texture and shading support the illustration but are not a '
    'substitute for information. Allow concise explanatory labels derived from '
    'the passage and labels clarifying real relationships, unless the user '
    'explicitly requests no text. Preserve explicitly supplied wording; do not '
    'copy the full narration onto the board. Use only well-established, directly '
    'relevant examples; never invent facts, figures, names, code, commands or '
    'relationships. Distinguish an illustrative hypothetical example from a '
    'factual claim; omit uncertain specifics rather than guessing. Use arrows '
    'only for a meaningful direction or relationship, and make that meaning '
    'clear. Match the reference craftsmanship while keeping the background '
    'clean, text readable and subjects complete. Detail density must follow '
    'the teaching need: keep simple ideas simple and split complex explanations '
    'into coherent scenes rather than shrinking details or adding filler. '
    'Keep logical groups separated for later animation. Before returning the '
    'result, check that each group explains the passage, relationships are '
    'accurate, and the composition is readable. $transparentElementBrief';

const planningVisualBrief =
    'For each scene, include in its image prompt the learning objective, the '
    'chosen visual structure, the meaningful groups and which script ideas '
    'they explain, useful functional details, concise on-image labels, and '
    'the intended relationships. Keep these as a compact production brief '
    'inside the existing prompt field, not extra response fields. Avoid '
    'repeating the full script or the shared style instructions. '
    '$explanatoryVisualBrief';

/// Full profile boards are not individual cutout stickers. A plain exterior
/// remains compatible with the existing white-background separation pipeline,
/// without forcing opaque reference media into white-bordered alpha cutouts.
const profileBoardExteriorBrief =
    'For this complete board, use a pure white untextured exterior canvas, '
    'with clean natural ink edges. Do not render alpha-cutout sticker borders, '
    'white outlines, label plaques or paper fragments around free lettering '
    'unless those constructions are actually part of the reference identity. '
    'Keep texture and shading inside illustrated surfaces, preserve intentional '
    'white fills and retain complete silhouettes with generous empty gutters. '
    'The editor handles later background removal and animation separation.';

String profileBoardVisualBrief({
  required bool hasProfileReferences,
  String brief = explanatoryVisualBrief,
}) => hasProfileReferences
    ? brief.replaceFirst(transparentElementBrief, profileBoardExteriorBrief)
    : brief;
