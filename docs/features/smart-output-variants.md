# Smart output variants

One source document owns artwork, narration, drawing order and timing. Output
variants store only scene placements and optional camera overrides. No source
artwork or recording is generated, copied into a variant, or replaced by AI.

## Responsibilities

- `OutputVariant` is immutable persisted presentation data. Old projects without
  `FlutterOutputVariants` retain their existing JSON contract.
- `output_composition.dart` resolves overrides into ordinary `DoodleProject`
  input for the existing planner and renderer. It validates exact scene/element
  membership, frame bounds, finite transforms, explicit group coherence, manual
  camera preservation and generated camera timing/continuity. Group anchors are
  resolved with local arithmetic, not approximate AI member coordinates.
- `OutputDraftCubit` borrows AI and snapshot capabilities, owns only a cancellable
  draft, and limits planning to two attempts per nonempty scene. Optional visual
  review checks the proposed rendered composition. A cancelled or late response
  cannot enter document history.
- `OutputVersionOperation` validates against the current source and commits one
  undoable approval or removal. Updating a version preserves the order and
  identity of unrelated versions. Changing its target dimensions creates a new
  version instead of replacing the approved version.
- Presentation widgets send intent. The output selector is separate from the
  editor and uses existing localization/theme contracts. Both small and larger
  previews use `ProjectPlanPreview` and the shared renderer/audio service.
- The dialog composition boundary owns and disposes its AI/audio resources;
  previews borrow them. `AudioPlayback` tolerates late calls after disposal and
  waits for pending pause completion before disposing native players.

## Behavior

The export dialog marks the original composition, lists saved versions and
indicates whether their composition inputs changed. Users can prepare, name,
review, update and remove versions. Multi-version export uses the existing export
service and save workflow for each selected output. Empty selections and stale
outputs cannot start export. Same-aspect resolution changes retain the original
composition without requesting AI.

The composition revision excludes display titles and shared narration/music.
Changing a recording therefore updates every output through the common source;
changing artwork, drawing order/timing or relevant project data requires another
review. Production never silently rebases stale placements.

## Validation and limits

Focused coverage includes independent saved versions, exact retained IDs,
missing/duplicate members, grouped transforms, source edits, manual and generated
cameras, unchanged source timing/audio, one-step history, removal/save/reopen,
same-aspect AI bypass, cancellation, bounded visual rejection, narrow Arabic and
English output controls, and closing a preview during a pending audio seek.

A real isolated macOS run used the owner's EP01_01_Scene 4 copy: 45 retained
artwork elements, visual AI planning/review, shared narration playback and native
1080x1920 H.264 export at 30 fps for 126.633333 seconds with a 48 kHz stereo audio
stream. The original project and test-copy SHA256 hashes matched. A second
fixture check compared every graphic's start/duration and representative reveal
progress values against the source, and captured frames at 15/25/45/65/95/120 s.
Private evidence remains in ignored `artifacts/review/smart-output`.

These checks do not guarantee perceptual quality for arbitrary artwork. AI
review is bounded and every scene requires user review. Complex connected
artwork can remain intact with whitespace rather than damaging its lettering or
relationships. Optional camera plans follow drawing reveal timing; this version
has no transcription or word-aligned narration planning. Camera visibility
checks sample geometric intersections, not semantic understanding of every
pixel. Platform release validation is provided separately by
`tool/prepare_release.py` on the immutable clean candidate.
