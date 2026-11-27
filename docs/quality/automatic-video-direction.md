# Automatic video direction

Scope: an explicit audio-led production operation in Video director. Existing
`create_video` and manual Visual Reference Studio remain available with their
existing behavior. `direct_video` is a new operation and the Direct from audio
button starts it before model review, rather than asking the model to confirm
whether it can change scene boundaries.

## Responsibility and preserved contracts

- ProjectDirectorTools validates selected scope and source identity, borrows the
  backup service and existing production/speech services, and commits once through
  EditorCubit. Explicit automatic production replaces the range from the first
  to last selected narration scene, including silent old artwork and cameras
  between them. This owner-approved behavior replaces the earlier guard that
  rejected all intervening visual content; fixed-timing creation is unchanged.
  Empty gaps and replaced nonempty silent scenes are reported separately.
  Intervening unselected audio (including muted clips), and locked/hidden artwork
  anywhere in the range, reject before backup or inference. Selecting all narration
  also clears structurally empty leading/trailing holds. Nonempty edge scenes
  remain outside the range; subset selection does not expand past its sources.
  Outside content, music, settings and project identity remain unchanged. New scene
  identities and camera removal inside the rebuilt range are intentional; later
  global scene times can move. No shared rendering, audio or storage behavior is
  changed by this scope correction.
- DirectorBackupStore writes a distinct original project before inference. The IO
  implementation encodes off the UI isolate, writes and flushes a temporary file,
  verifies SHA-256 and renames it. It never uses the user's save/autosave path.
  Original backups survive failed and cancelled attempts and are not auto-deleted.
- DirectorNarrationTrack and DirectorStoryPlan validate ordered audio coverage,
  complete inclusive word ranges, references, limits and optional single-token
  text corrections. Audio bytes, original trims, gain, processing backups and
  silence inside clips are retained. Old scene placement gaps are compacted;
  muted clips are excluded. Source ownership is retained per word. At the first
  word of a new recording, a scene boundary uses that recording's source start,
  keeping its leading pause with the speech instead of creating an empty
  per-clip transcript in the preceding scene. Within a recording, word cuts
  remain unchanged. Full-source endpoints retain canonical original trims;
  no silence is removed and shared SpeechTranscript validation stays strict.
  Complete source trims can extend beyond obsolete
  drawing boundaries. Corrections retain source words and reasons, never alter
  voice data or synthesize missing narration. Storyboard response field limits
  match local validation. One invalid-plan repair is allowed before image
  generation. It receives the exact rejected candidate plus a specific semantic
  reason and bounded board/visit identifiers; a second invalid response reports
  that cause and fails without document changes. Coverage and source timing rules
  remain unchanged. The director must not substitute the old timeline as a fallback.
- DirectorAutomaticProduction owns the temporary candidate only. Unique boards
  are generated once through ReferenceProduction's existing isolated
  ReferenceCubit session, generation, separation, repair and vector preparation.
  Adjacent visits to the same board are merged into one full speech window to
  avoid rushing the draw and then duplicating static holds.
  Repeated board visits clone prepared artwork with fresh document IDs and appear
  intact. They do not trigger another image request. New boards carry explicit topic keys, so a longer explanation can use several
  different boards without an unnecessary overview return. Multiple detail topics
  require one overview and a return to it between different topics. Older plans
  without a topic retain their board key as the topic; no name-based inference
  or saved-project migration is performed. The topic is kept in new scene provenance. Focus text is
  provenance, not a claim of an automatic camera zoom.
- DirectorBoardIntegrity compares completed prepared artwork with its approved
  image through the shared scene renderer. It compares strong foreground pixels
  against the actual canvas background, including alpha, allows antialiasing and
  never upsamples beyond source resolution for this check. Material missing ink
  triggers intact-board conversion through the existing vectorizer and another
  verification. The approved original is retained and the fallback is reported:
  its parts cannot animate separately. A failed fallback rejects the whole batch.
  This is a conservative loss detector, not a subjective quality score.
- Automatically generated scenes share a persisted opt-in narration mix group.
  Their sequential audio partitions do not attenuate one another because of new
  scene boundaries. Existing unmarked scenes retain established normalization;
  music and original-video mixing are unchanged.
- The existing SceneSyncCubit, timing fitter and ProjectPlan validate candidate
  duration against speech. All generated content is prepared before one document
  commit. Stale results and failures cannot partially replace the document;
  Undo/Redo uses ordinary editor history. Borrowed services are disposed by the
  existing dialog composition, not production sessions.

## Limits and qualification

Automatic direction requires selected project narration or an external recording,
a style reference, image generation and backup support. External narration appends
a new sequence; project narration replaces a continuous selected range. Hidden or
locked artwork remains protected. The fixed-timing command still preserves source
scene IDs, audio placements, cameras and exact old boundaries.

The storyboard is bounded to 12 unique boards, 36 visits, 64 term corrections and
the existing 600-element director limit. Reused overview art appears intact rather
than being redrawn. Tight speech windows may use direct appearances. Generated
lettering is artwork; native text elsewhere remains editable. Model-generated
quality, handwriting, separation and perceptual synchronization require actual
visual/listening review. These are not guaranteed by schema validation or rendering.

Regression: `test/video_director_automatic_test.dart`, the automatic intent test in
`test/video_director_cubit_test.dart`, existing reference-production parity and
fixed-timing tests are registered in the `video-director-production` contract.
The real inference/native export review supports `DIRECTOR_REVIEW_AUTOMATIC=true`
with explicit isolated audio/reference/output paths. Full suite, macOS Release,
strict signing and native/manual acceptance remain required before stable release.

The silent-intervening-scene regression is exercised through the pure scope rule
and the full production host with exact original backup, outside-scene identity,
source audio metadata, save/reopen and single-step Undo/Redo assertions. Protection
cases reject before backup/image requests. The opt-in native real inference review
also supports `DIRECTOR_REVIEW_SILENT_GAP=true` to reproduce this timeline shape.

The multi-board topic fixture was captured during planning of 24 real ordered
recordings, 1,401 words and 558.229333 seconds. The old rule rejected adjacent
Hosted repository/configuration boards as different topics. Regression coverage
accepts that same explanation with explicit topic grouping and still rejects a
missing overview between Git and Path, retaining complete original word/audio
coverage. This is a planner/validation correction, not a rendering refactor.

The same real long-plan attempt also exposed silence-only fragments at recording
joins. New coverage checks three sources with distinct leading/trailing pauses,
both source-boundary and within-source cuts, preserved trims/data/gain, and
nonempty prepared per-clip transcripts without inventing words for silence.
The isolated actual 1,401-word candidate now validates as 12 boards / 18 visits;
this qualifies planning/audio partitioning, not generated imagery for the whole
lesson or subjective listening. No original user project is modified.
