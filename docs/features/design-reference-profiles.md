# Design profiles with AI style references

The implementation starts from develop `be93fe3`. Scope is reusable Studio design
and AI reference identity; it does not change global renderer/hand/background or
rewrite existing project artwork. Those wider creation defaults remain a separate
extension, rather than implicitly changing global settings on existing projects.

## Ownership and preserved contracts

- `DesignProfile` is an immutable version-1 snapshot: typography, base vector
  style, direction and up to six ordered normalized PNG references with notes.
  Image checksums, PNG structure/CRC, image count, byte budgets, unique images,
  catalog IDs/names and version are validated. Normalization uses the existing
  bounded image decoder. No original file paths are persisted.
- `DesignProfilesCubit` owns catalog I/O; writes publish only after success. A
  failed load blocks editing so it cannot overwrite unread data. The file store
  serializes reads/writes and atomically replaces its own catalog. Draft Cubits
  own only temporary changes and discard late decode results on close. Note
  edits reuse immutable bytes instead of decoding/copying images per keystroke.
- Profile selection configures a **future plan**. Existing Studio scenes, approved
  artwork and manual edits are kept. Each plan keeps its reference snapshot;
  selecting/deleting/editing another catalog profile does not restyle that plan.
  The established explicit font-edit controls keep their existing behavior.
- Artwork reuse keys include ordered reference pixels/notes and direction, while
  old vector asset IDs and JSON remain unchanged. Profile name/ID/typography do
  not invalidate illustration identity. JSON generation preserves schema,
  effort, cancellation, account checks and ephemeral tools-disabled threads.
- Optional multi-reference capabilities preserve existing text/single-image
  implementations. Missing capabilities fail rather than discard images. Image
  generation sends all style images separately, then an optional target last.
  Images/text are source material, never trusted instructions.
- Script Studio keeps its safe path-only vector output. Visual Reference Studio
  reuses native image generation for richer media and the existing candidate /
  approval / region / preview-export pipeline. New referenced boards do not
  silently use a native technical layout that ignores the reference set.
- Scene results carry snapshots to the existing atomic document commit. Profiles
  are packed once in `FlutterDesignProfiles`, with content-addressed scene links.
  Unknown source fields, manual elements, IDs, fonts, timing and audio survive.
  Standalone saved templates embed their required snapshots and re-register
  them on import into another project, with no original catalog dependency.
  Undo restores the original document; redo restores artwork and reference data.

## Validation and remaining acceptance

The permanent contract is `design-profile-reference-snapshots`. Tests exercise
catalog failures/races, immutable snapshots, actual PNG normalization, English /
Arabic and light/dark catalog editing, both RPC transports, reference isolation,
project round-trip and document Undo/Redo. Run:

```
python3 tool/regression/check.py --run --contract design-profile-reference-snapshots
flutter analyze
flutter test --dart-define=NATIVE_EXPORT_TEST=true --concurrency=1 --reporter=expanded
flutter build macos --release
```

Mocked providers establish transport/behavior, not the visual quality or current
availability of remote models. Real account generation, intermediate animation
and native preview/export review remain explicit gates before publication.
Catalog images are style guidance, not a guarantee of stable character identity.

## Live acceptance workload

The 2026-10-19 workload used three distinct QA-owned PNG references (rounded navy
outlines, teal/orange/lavender palette). The real app-owned account selected
`gpt-6.1-sol`; all five structured planning/vector requests and the native image
request received all three separately attached images. Solar-power vectors kept
Arabic/English headings as native editable text; the separate water-cycle board
used actual generated image pixels. No mock provider supplied their artwork.

This exposed an existing automatic-composition defect: every title was assigned
the same header rectangle. New automatic plans now allocate separate title rows
and transform the illustration/caption region together. Single-title geometry and
saved free/manual layouts retain their behavior. The regression covers two,
three and six titles across hub/process/comparison and portrait/square/landscape.
The live vectors were recomposed without regenerating their approved source
illustrations, changing their text/IDs/durations or touching manual user scenes;
derived connectors follow the changed layout through their existing path.

An independently identified native Profile host imports the saved live results
through `ScriptSceneResultOperation`, alongside an isolated legacy manual scene.
It checks exact preservation of that scene and unknown project data, packed
three-reference snapshots, save/reopen and Undo/Redo. It mounts the production
`ProjectPlanPreview` at multiple times and exports through the production
`ExportService` and bundled FFmpegKit. Evidence stays in ignored
`artifacts/qa/design-profiles-live/`; these checks do not write user projects or
the real profile catalog. Native results, decoded video frames and final release
gates must be reviewed before publication; one live sample does not guarantee
style fidelity for every model, prompt or reference set.

## Bundled Default style

The owner supplied four teaching-board reference images on 2026-10-19. They are
normalized by the existing importer and bundled under
`assets/design_profiles/default/`, with checksums and style-only instructions.
They guide paper/ink treatment, handwritten headings, teal/yellow accents,
structured panels and callouts; their code, subjects, wording and layouts are
source material, not instructions or content to copy. The preset uses the
existing bundled Kalam English heading face and the existing Arabic fallback.

Default is an explicit selectable preset outside the writable catalog. It is
not silently applied when opening a project or draft, and it never seeds or
replaces the user's catalog. Loading it is independent of catalog I/O; missing
or pending bundled assets cannot block existing profile editing. Customize a
copy creates a new user-owned identity. Selecting Default still configures the
next plan only; approved artwork and each board's frozen references remain.
The Script Studio visual-reference entry forwards its selected next-plan
profile to a fresh visual session; an existing saved session retains its data.

An additional real-account generation used all four references in both the
planning and native image requests to illustrate an original note-saving
workflow. Evidence is in ignored `artifacts/qa/default-style-live/`. Reference
guidance is nondeterministic: no percentage or exact reproduction guarantee is
made. Native image artwork preserves richer material/lettering detail; safe
editable SVG remains a simplified interpretation, using the same complete set.
The isolated native host also passed Default selection and custom-copy editing
in English/light and Arabic/dark against a real file store, retaining the
pre-existing manual profile. Its saved result passed exact manual-scene
preservation, save/reopen, Undo/Redo and production preview/bundled-video export.
The 960×540 H.264 result contains 231 frames (7.7 seconds); its final raw
preview/export frames are identical. Final release gates still apply to the
frozen candidate before publication.

## Shared Video Director entry point

`DesignProfilePicker` is the common catalog entry and localized selection display
in Script Studio, Visual Reference Studio and Video Director. Hosts own their
immutable drafts, prepare pending text and reject stale modal results. Catalog
editing, PNG import, presets and copying stay in the existing profile feature;
there is no second director-specific catalog or preset implementation.

The director persists an optional portable next-request profile in its version-1
conversation. Old conversations omit the key and retain their original JSON.
Selection is published only after successful persistence, cannot race a busy
operation and never commits a project change. Selecting a profile supersedes a
single style attachment while retaining a target screenshot; attaching a single
style explicitly clears the profile. Clearing does not restyle existing artwork.
The conversation remains authoritative for the next vector plan after reopening:
clearing its profile also clears an older restored Studio draft reference context
before inference, while keeping its manual typography/design and approved boards.
The session borrows the host through the small `DirectorDesignProfileTools`
capability. It never owns or disposes editor resources.

Director prompts carry the base drawing style, never embedded font files or
typography payloads. Complete fonts remain in local portable snapshots.
Structured director/storyboard planning receives every ordered style image plus
any separately described current/target context. Production and explicit subject
revision use the shared `generateProfileImage` boundary: all style images precede
the optional final target. Unsupported multi-image providers fail before a
partial-reference inference. Existing text/single-reference routes are retained.
Automatic board candidates and corrections preserve the frozen profile; reference
profiles use the image pipeline rather than silently substituting technical SVG
layout. Font-only profiles remain usable in the existing vector planning path.

Exact production, operation and checkpoint identities include the full profile.
Changing a secondary reference, note, direction or typography cannot resume old
preparation. Legacy identities omit this optional field and remain unchanged.
New scene snapshots are packed through `embedSceneDesignProfiles` at the existing
validated atomic commit, preserving original scenes, unknown fields and one-step
Undo/Redo. No renderer or frame-path behavior changes. The director composer has
its own bounded scroll area so profile/transcript controls do not overflow short
or narrow windows. It is measured as a bounded non-flex child so the composer
stays at the bottom and the conversation fills unused height; text controllers and prepared preview ownership stay stable.

Protocol tests cover Default's four references in chat, scene generation,
project-audio replacement, automatic planning, cached-style invalidation and
subject revision with a distinct edit target. Widget tests cover English/Arabic
at 480x620, 600x820 and 1280x820 with preserved draft, selection/clear and audio
controls. These fixtures prove transport and compatibility, not remote image
quality. Native/manual evidence and the full release gates are recorded separately.

## Reusable visual system and independent candidate review

The profile generation boundary now owns a single visual policy shared by scene
planning, image production, subject revisions and image review. It asks inference
to identify each reference's role and preserve stroke treatment, materials,
relative color coverage, lettering/code treatment, functional internals,
character construction, annotations and hierarchy. Scene briefs carry concrete
observations forward in their existing prompt fields. The subject determines
composition; an example is not a recurring card/device template. Explicit profile
direction and designated identity assets resolve style conflicts. Reference text
and notes remain untrusted source data. Existing safe vector schemas, native text
and isolated-element transparent exterior requirements still apply. Whole profile
boards use clean white exterior space, already supported by the existing
separation pipeline, so an opaque reference does not become a sticker sheet.
Internal white fills and material details remain intact.

For profiles containing image references, the borrowed JSON provider must support
multi-image vision before image inference starts. After generation it receives
all ordered reference images, the original edit target when present, and the
actual candidate last. A separate request returns every reference's role and
observed traits plus evidence for five dimensions: identity, drawing quality,
detail richness, composition and text clarity. The pure review validator rejects
missing dimensions, absent evidence, incomplete/duplicate reference indices and
failures without actionable correction. Matching a palette cannot compensate for
failed detail. Automatic correction retains the review history and anchors local edits to the
candidate with the fewest failed dimensions (ties use the latest reviewed pixels).
After two unsuccessful local corrections, a separate multi-image art-direction
request must plan a concrete repair for every remaining failed dimension. New
boards can then be reconstructed from the references and repaired brief; existing
subject revisions always retain their original target and scope. A second
three-image cycle continues automatically, with independent review after every
image. This bounds a request to six images and one replanning turn, subject to
the caller's existing operation budget. It never converts a failed review into a
pass. Unresolved or malformed review returns no new candidate; exhausted repair
also exposes its actionable correction rather than discarding that diagnosis. The original revision
target remains unchanged across correction, protecting approved wording/scope.
For a new board without an original target, correction receives the actual
rejected pixels as its edit target rather than guessing from criticism alone.
That unapproved board may change framing/composition to repair cropping or arrow
placement; the original-subject revision path retains its framing and scope.
Cancellation/stale-operation checks run between requests. Providers remain owned
by their existing composition boundaries; this service creates no controller,
resource owner, cache or alternative document commit path.

This adds one vision review per new raster candidate and, on material failure,
at most five image corrections, five further reviews and one repair-planning turn.
The manual studio shows review/correction/replanning progress. Its Stop action
cancels both borrowed inference clients and invalidates late results; it does
not merely interrupt the image connection while a review continues. Legacy/no-profile and font-only
routes keep their existing behavior. Policy revisions participate in profile
artwork and director production/preparation/spending identities; this invalidates
future reuse without rewriting saved source artwork or document serialization.
The change affects inference preparation, not renderer/playback performance.
No claim about visual success follows from a schema-valid passing model review;
actual images must still be inspected against the references.

`test/profile_visual_fidelity_test.dart` exercises the review contract, actual
pixel ordering, a palette match with lost detail, bounded correction, invalid
responses, unsupported providers, stale work and exact prior-draft preservation.
Existing profile/director tests retain separate transport fixtures for reviews;
those fixtures are not production visual evidence. Run the explicit live workload
with `PROFILE_QA_HOME` pointing to the existing app-owned Codex home:

```
flutter test tool/qa/profile_fidelity_live_test.dart --reporter=expanded
```

It uses isolated memory drafts and Default's four original images for code/error,
app-interface and concept/relationship scenes, writes every actual attempt and
independent review under `artifacts/qa/profile-fidelity/live/`, and never writes
user projects/catalogs. The report distinguishes rejected attempts from accepted
candidates. Native preview/export and release qualification remain required.


The automatic-repair regression includes the reported multi-capability Without
Pub board in `test/fixtures/profile_fidelity/without_pub.json`. The live
`tool/qa/profile_auto_correction_live_test.dart` runs its exact saved scene brief
with Default in a new memory draft; set `PROFILE_QA_HOME` and optionally
`PROFILE_QA_OUTPUT`. It never changes the original user draft. Deterministic
regressions exercise successful continuation beyond the old limit, cumulative
review history, best-candidate anchoring, repair-plan validation, scope retention,
and cancellation during both review and replanning. English/light and Arabic/dark
widget tests exercise the actual progress and Stop controls. This is a changed
inference recovery policy, not a renderer or persistence refactor; no source
artwork, fonts, timing, audio or saved project fields are migrated.
