# Video director conversation

Open **Tools → Video director** in the drawing editor. The existing Script Studio,
visual-reference, manual editor and export workflows remain available. The director
uses the same dedicated local Codex/ChatGPT connection and saved model/effort
choices. It does not inherit desktop credentials, fall back to API billing or
purchase quota. Account availability and inference still depend on the signed-in
account and installed server.

Use Discuss for a conversation with locally enforced read-only commands. Select Create and edit to authorize production operations for subsequent requests; no per-scene approval is required. Paste a script and explicitly ask for creation. The director
can generate complete editable scenes, append them in one document Undo step,
review rendered frames, change individual geometry/plain text/timing, move groups
using the existing layer policy and `EditorCubit.applyDrawingOrder` commit, append camera moves, reorder scenes and redraw a
vector present in its current generation draft. Explicit `revise_elements` requests
can also revise existing saved/imported vectors and ordinary raster subjects using
the current artwork rather than a stale generation draft. It cannot edit rich-text runs, individually move grouped members, override synchronized
manual timing or silently delete existing scenes. Save/export requests open the
existing native host flows; the user chooses settings and destination. A returned
export dialog is not proof that a file was saved.

Choose an edit scope: elements named/shown in the request, the current editor
selection, or the current scene. Group selection retains the editor's existing
group-unit policy. Use **Attach image** to attach a **Target screenshot** for
identifying subjects and a separate **Style reference** for line treatment,
palette and illustration detail. Both images are temporary PNG/JPEG inputs
(10 MB, 16 megapixels maximum), normalized to bounded analysis images. They
are not stored in conversation/project data and must be reattached after closing.
The model receives the actual scene and separately identified image panels;
text inside images is data, never an instruction overriding the user's request.
When identification is ambiguous, inspect/clarify before editing.

An explicit illustration revision preserves IDs, geometry, grouping, timing,
camera and audio. Up to 40 requested drawings plus native text/connector style
edits can be prepared and committed together as one Undo/Redo step. A failed,
protected, cancelled or stale batch leaves all document elements unchanged.
Native text remains editable; rich formatting and embedded SVG lettering/images
are protected. Path-only regeneration refuses embedded text/images before inference. Ordinary raster
revision prompts preserve existing words exactly rather than removing them.
Attached connectors retain their existing anchors and support an additive requested stroke color.
Raster revision uses the existing ChatGPT image service and current rendered
crop; unavailable image capability or protected reveal regions are reported,
never replaced with silent flattening or a second scene renderer. Vector style
transfer remains within the existing path renderer's capabilities; photographs,
gradients and arbitrary effects cannot be promised as equivalent vector output.
The original current-draft redraw/manual-divergence guard remains unchanged.

Attach an audio recording after explicitly preparing the existing speech model if
it is missing. No model is downloaded merely by opening the director. Review the
transcript before requesting creation; replace/re-record an inaccurate recording.
The recording transcript is the content and timing authority. Scene narration must
retain all normalized spoken words in order. Local logic partitions the original
recording at real word boundaries, preserving silence and source bytes. If a plan
omits/reorders content or has overlapping ambiguous boundaries, no scenes are
committed. The existing Scene Sync scheduler, visual semantic linker and clearance
rules synchronize the new drawings. Existing synchronized scenes can be rescheduled
through that same draft path; manual pins remain protected.

A script alone produces visual scenes and stored narration text, not synthesized
speech. An attached recording is retained in generated project scenes. Attachments
not yet used in a committed project are temporary and must be reattached after
closing. Conversation history is saved separately per project ID (64 messages,
with a bounded recent prompt); it does not change project serialization. Reopening
history never replays prior tool calls. The director generation draft has a separate
key from the manual Script Studio draft and retains completed asset requests for
retry. Do not treat conversation/draft recovery as saving the main project.

## Responsibility and preservation contracts

- `DirectorCubit` owns conversation/busy/cancellation state and the bounded
  schema-response loop. It borrows AI, tool host and repository; it closes none
  of those borrowed dependencies. Native dynamic-tool protocol is not enabled:
  the existing schema-only transport returns validated declarative app commands.
- `DirectorTools` is the actual external dependency boundary, exercised by both
  production and deterministic test hosts. `ProjectDirectorTools` borrows the
  editor, Script Studio, speech and waveform providers. It owns only temporary
  synchronization drafts and their temporary editors, which it disposes.
- Pure scene-edit and recording-partition functions validate data before mutation.
  They retain IDs, fonts, unknown fields, audio, unrelated scenes and group order.
  Reordering shares `LayerOperations` and the existing order commit, with no separate persisted order. Explicit layer moves retain the established ability to move locked/hidden rows; their geometry remains protected.
- Document history remains in `EditorCubit`. Each successful command commits once
  after shared `ProjectPlan` validation; no-op edits add no history. Creation
  commits only after all scenes and any speech synchronization succeed. Stale
  project identity/epoch/revision and cancellation are checked around awaits.
- Composition owns the dedicated StudioCubit/AI, speech engine, playback and
  DirectorCubit and the separate existing reference-image service. The artwork
  revision service borrows inference/artwork dependencies and returns candidates;
  it owns no document state or history. Preview uses shared `ProjectPlanPreview`, audio and DoodleRenderer.
  Prepared preview Futures stay stable across unrelated chat/account updates.
  Review frames are capped at 1024 pixels on their long edge and native images
  are explicitly disposed. No heavy preparation happens in build/frame callbacks.
- The client limits each request to 16 steps and project context to 600 elements.
  It sends compact metadata and transcript text, not embedded audio/font bytes.
  Failed operations become tool results; the model must explain remaining work.
  The current user intent is the authorization boundary for generation/edits.

## Validation and limits

`python3 tool/regression/check.py --run --contract video-director-production`
runs domain, conversation, actual-renderer host and bilingual widget contracts
alongside existing Script Studio and Scene Sync tests. The native review is:

```
flutter test integration_test/video_director_native_test.dart -d macos
flutter test integration_test/video_director_revision_native_test.dart -d macos
```

It uses deterministic agent replies with actual macOS rendering, document
save/reopen, Undo/Redo and MP4 encoding, and writes owned QA output in the native
temporary directory. It does not establish real model artwork or speech quality.
The additional `--dart-define=DIRECTOR_LIVE_REVIEW=true` checks a real signed-in
structured response. A complete live acceptance still requires an approved real
recording, repeated conversation edits, frame inspection and listening to both
playback and export. Still frames do not establish motion/audio quality. Required
full-suite and Release-build gates remain in force. Publication must use a clean,
validated candidate and must not absorb unrelated pre-existing work.

Recorded generation starts new artwork with the shared minimum drawing duration. Zero-duration artwork at the start of an existing scene retains the existing already-present/pinned synchronization policy. Tight speech windows may propose direct appearance through the shared scheduler; tool results report each affected cue in `synchronizationNotes`, and the director must disclose this instead of claiming that every element is hand-drawn.

New recording partitions have an exact scene boundary. An unpinned optional accent that extends past the partition is omitted and reported; overflowing original artwork or pinned cues require review. This uses the existing synchronization composer and renderer, retains all original artwork and source recording bytes, and does not change normal synchronization of existing documents or their intentional holds.

## Textured style references (0.8.151)

An attached style reference now uses the existing image-enabled app connection for
individual illustrations, including vector targets. It retains the actual
reference medium (ink texture, hatching, shading and filled detail) rather than
forcing the result into the path-only drawing schema. Native text and attached
connectors keep their edit path, so the board is not flattened into one bitmap.
The original SVG, IDs, layout, timing, source audio and manual metadata are
retained; atomic Undo/Redo restores the original. Existing image settings stay
unchanged. A newly textured vector inherits the scene entrance through the
existing per-image metadata: raster reveal is not synthetic pen strokes.

`artworkMode: vector` explicitly keeps vector targets on the prior safe path
renderer, with its flat-fill/texture limitations. Default reference matching
requires the existing image-generation capability; unavailable/failed image
generation returns an honest failure without a simplified-vector fallback or
partial document commit. The owner remains signed in and the service borrows only
the app's own connection, never desktop credentials or API billing.

Creation applies the reference before the new scenes commit, then reports
`referenceStyledGraphicIds`; the model must not regenerate those subjects again
just to apply the same reference. Each candidate remains bounded by the existing
image validation and renderer. Later generation failures/cancellation leave the
whole uncommitted scene batch unchanged. Native text still uses installed project
fonts; reproducing raster handwriting in editable text is not claimed.

The conversation supplies a locally enforced review budget: at most four frame
checks (one before-style plus early/middle/final) and two post-inspection repair
commands per request. This is separate from the general 16-step limit. The model
must finish after representative checks; a local limit message clears busy and
keeps completed edits undoable. A transport timeout gets its own message. The
account row displays the current director operation while busy, rather than
claiming a ready preview means the request finished.

`test/video_director_texture_render_test.dart` compares textured intermediate and
final frames through the shared preview/export renderer. With
`--dart-define=NATIVE_EXPORT_TEST=true` it also performs actual H264 export. The
fixture is an isolated generated document, not a copied user scene or proof of
arbitrary future AI quality. Real-reference inference evidence and visual review
remain separate from deterministic preservation tests.


## Shared visual-studio production (0.8.152)

With a style reference attached, creation now uses `ReferenceProduction`, which
owns a private draft `ReferenceCubit` session and borrows inference/vectorization
from the composition root. The manual studio and automated director call the same
`plan`, `generate`, `approve` and `prepareScenes(separateElements: true)` methods.
There is no duplicate board prompt, segmentation, cutout repair, tracing or render
path. The manual studio retains its repository, approved boards, edit controls,
serialized defaults and image-service ownership. Automated drafts are in memory
and never read/write the manual repository; failed attempts need a new request.
Completed document changes remain undoable through the editor.

Planning optionally receives indexed original words and their actual times. It
returns inclusive source-word ranges, checked for contiguous exact coverage
before image generation. The host derives narration from those ranges rather
than accepting rewritten model narration. The optional board `narration` field
round-trips without changing legacy keys/defaults; ordinary manual planning keeps
its existing schema and scene-count behavior (1–6 per planning operation).

Full boards receive the actual style reference and are separated/prepared through
the studio's existing repair and vectorization. The director then applies the
existing semantic scene synchronizer and recording-boundary validation. Original
recording bytes, gain and pauses remain intact; new scenes append once in one Undo
step. Cancellation, incomplete ranges, image/separation/conversion/sync failure
and intervening edits never commit a partial batch. A content-keyed saved production identity rejects repeated creation before new inference, including after save/reopen; Undo removes that identity with its generated scenes. Existing vector/no-reference
creation and revisions of existing individual elements retain their paths.

Generated board lettering belongs to the artwork and is not automatically native
editable text. Full-board generation/separation can still require visual review;
sharing the workflow does not guarantee perfect images or exact semantic timing.
The existing bounded frame review remains in effect. Low-confidence timing notes
remain visible; source audio is never stretched to conceal timing problems.

Regression coverage compares automatic/manual prepared artwork and tests mixed
Arabic/English word coverage, word timing, isolation, resource ownership, failure,
cancellation, stale edits, audio partitions, save/reopen and one-step Undo/Redo.
`test/video_director_visual_review_test.dart` is an explicit opt-in real-inference
and native-export gate, not a fake service or an unattended network test. Supply
DIRECTOR_REVIEW_HOME, DIRECTOR_REVIEW_SUPPORT, DIRECTOR_REVIEW_AUDIO,
DIRECTOR_REVIEW_REFERENCE and DIRECTOR_REVIEW_OUTPUT as Dart defines, together with
DIRECTOR_VISUAL_REVIEW=true and NATIVE_EXPORT_TEST=true. It uses the app's existing
signed-in connection and saves original generated boards, proposed regions,
project, transcript, frames, MP4 and measured validation in the chosen QA folder.

## Existing timeline narration (0.8.153)

Choose **Use project audio**, select the narration scenes, then **Use selected audio**.
Scenes follow project order; clips follow their existing local start times. Selecting
and transcription do not edit the document. **Create and edit** followed by a
creation request explicitly replaces the drawings in those selected scenes, rather
than appending duplicate scenes or narration. Unselected scenes remain untouched.
The choice dialog states the replacement behavior before audio is attached.

Each selected scene retains its ID, position, cameras, transition and duration.
Original audio placements, embedded bytes, processing backups, trim, gain and gaps
remain exact. Analysis-only intervals use the shared preview audio regions, capped
at the scene boundary and natural source end. Muted/outside clips and background
music are not narration input. Legacy durations use the shared waveform reader.
Overlapping/invalid narration is rejected using the established audio rules.

A style reference uses the same complete-board production and separation as the
manual visual studio. Existing scene boundaries are authoritative: generate one
complete board per selected source scene, then synchronize its meaningful groups
against all that scene's prepared clip transcripts. The no-reference/explicit
vector path uses Script Studio with a checked single-scene plan. Default manual
planning remains unconstrained. This input does not automatically split, merge or
extend existing scenes. Short narration may require direct appearances.

The host checks the complete candidate timeline before committing all replacements
as one Undo/Redo step. Protected locked/hidden drawings reject the batch. A failed
board, Stop, intervening edit or stale source cannot commit partial replacements.
Reselect project audio after a document edit or completed replacement. Switching
to an external attachment replaces the temporary source only after successful
analysis; removing the attachment clears either source without editing the project.

Responsibilities: the director Cubit owns source-selection/busy state; the host
borrows the document, waveform reader, speech and production services. Pure project
audio logic resolves audible source selections and validates prepared transcripts.
Document history and rendering remain in the existing editor/shared engine.
Native live qualification adds `DIRECTOR_REVIEW_PROJECT_AUDIO=true` to the existing
opt-in visual-review command, preserving its default external-recording test.
