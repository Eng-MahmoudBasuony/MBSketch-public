# Scene synchronization with narration

The Scene menu opens an isolated synchronization draft. It uses the scene's
existing recording placements, allows additional audio and trim audition, and
accepts a plain-text script. Nothing changes the document until reviewed Apply.
Semantic drawing order is enabled by default and explicitly editable because
drawing order is also compositing order. Older manual timings without provenance
can be protected using **Pin all existing element timings** before analysis.

## Processing and ownership

`SpeechTimingEngine` owns transcription and cancellation. The bundled Apple
Silicon whisper.cpp v1.8.7 helpers use Metal/Accelerate; source and binary digests
are in `assets/native_tools/whisper/provenance.json`. The first-use download is
574,041,195 bytes (approximately 547 MiB); no recording is uploaded for speech
analysis. `large-v3-turbo-q5_0` replaced the evaluated small quantized model after
the real mixed Arabic/English Hosted recording produced poorer recognition.
The helper and model carry their respective MIT license notices. Rebuild with
`python3 tool/build_whisper_macos.py --source <pinned-checkout> --build <build-dir>`.
Compiler/SDK changes can change binary hashes; rebuild is not a claim of bitwise
reproducibility. The sandbox helper is ad hoc signed with inherited sandbox
entitlements. This does not claim Developer ID signing or notarization.

`SceneSpeechLinker` borrows the existing Script Studio account connection. It
sends a scene snapshot, element descriptions, optional script and recognized
words for visual semantic links; it does not invent audio timestamps. AI links
must retain each visible original exactly once and pass the pure scheduler's
ID, range, dependency and region validation. Meaning is grounded in the actual
recording; the script improves context but does not replace recognition.
When a free accent is rejected for artwork collision, one optional AI review may
refine its region or native tool. A pure merge preserves all reveal links, spoken
words, accepted points and pins. A failed review retains the prepared draft. This
review runs only on fresh analysis, never during playback or local timing edits.

`WhiteboardSyncPolicy` schedules a single pen lane: reveal may complete during
explanation; dependencies precede arrows; accents follow their target and the
matching emphasis phrase. It reserves shared phrase windows and rejects
accumulated drift. Tight windows prioritize content, drop optional accents, or
use an instant reveal. Unsafe geometry and unresolved pinned overlaps are shown
for review. Completed boards retain already visible content.

The 0.8.134 refinement gives free reveals a 0.25-second visual lead, scales
computed drawing duration by 0.7, and caps a free reveal at 4.5 seconds. Pinned
timings remain exact. Normal reveals cannot start more than 0.35 seconds late;
connectors use their spoken phrase window because both endpoints must exist.
Already visible information and direct reveals retain their established rules.
A graphic may contain up to three distinct teaching regions, each with its own
spoken word, reason and native pen gesture. These are limits rather than quotas.
Older single-emphasis evidence remains readable; extra points share the same
ordinary-graphic persistence, preview, pinning and Undo paths. Overlapping target
regions cannot accumulate a ring and underline for the same point. Free duplicate
marks are omitted, while conflicting pinned choices require review. Prepared
accent geometry also participates in conservative collision checking.

Later educational accents occupy idle gaps in the already prepared pen lane;
intervening reveals are never delayed to make room. A pinned later accent that
conflicts with a reveal is reported, not silently moved. Partial resynchronizing
uses reveal ranks only, so a deferred accent cannot reorder its target.

Semantic requests now receive each element's safe native emphasis options.
An unsafe free ring can adapt to corners, an underline or a short native pointer;
a tightly spaced underline can use a shorter, 1.5-unit native line. A pointer
stops outside the protected term and carries ordinary editable arrow geometry; crowded underline
ends can use a central 60-percent span, always below protected content.
Fixed/manual shape choices are retained and conflicts are surfaced. Coverage
comes from shared settled rendering, including rotation and content alignment.
Only corner-connected, low-contrast board padding in verified reference artwork
is eligible for clearance; enclosed white fills and ordinary native white fills
stay protected. Unknown or undersampled content retains bounding protection.
The cache is scoped to the immutable draft source and bounded to 8 MiB total
alpha pixels across full-neighbor coverage and target-detail coverage. Verified pale paper and highlighter fills are permissible annotation surfaces
only inside their own target. Classification uses actual board compositing and
connected surface color, size, density and aspect rather than erasing all light
pixels. Gray/white lettering and small details retain protection;
neighboring white fills retain full protection. Lettering and colored ink remain
protected. Image readback is asynchronous, reduction/flood fill and painted bounds run in workers,
and temporary images are disposed. No coverage work runs during playback.

`SceneSyncCubit` owns temporary draft state and borrows the editor's artwork and
waveform repositories. It prepares only the current scene through the shared
`ProjectPlan` and renderer. Native inference/decoding run outside Dart's UI work;
hashing and transcription parsing use worker isolates. Scheduling and mark
geometry run only when the draft changes. Playback consumes an already prepared
plan and never invokes speech or linking. Rapid timing edits are debounced;
generation tokens discard obsolete preparation and cancellation stops owned
inference, downloads and FFmpeg sessions. Dialog composition disposes its own
speech, AI and audition resources, not the editor's borrowed artwork store.

Speech caches include engine/model, audio bytes, trim, source duration, placement,
language and vocabulary; only successful results are retained. Vocabulary is
stable across graphic reordering and ignores generated marks. Semantic caches
include transcript identity, script, rendering settings and original graphic
content/geometry. Timing, drawing order and synchronization provenance do not
invalidate valid semantic links. Saved links are validated again before reuse.

## Editing, persistence and history

Each reveal and proposed accent has editable start/duration and pin flags.
Word-range edits keep both pending endpoints and reject invalid ranges; valid
changes resynchronize that element without moving unrelated cues. Selected-only
resynchronization retains other timings and order. Invalid numeric editing cannot
apply stale accepted values. Ordinary inspector timing edits persist pins;
edited generated-mark geometry is retained, and deleted generated marks remain
disabled in future synchronization sessions.

Applying checks exact document identity, epoch, revision, original IDs/content,
locks and group member order. The committed graphic sequence remains the source
of drawing/layer order. Marks are ordinary existing drawing graphics, rendered
and exported by the shared pipeline. Camera/audio placements do not move
implicitly. Hold duration preserves the existing scene boundary instead of
adding the previous audio-filling hold twice. One Apply creates one Undo/Redo
entry; a no-op creates none. Cancel never changes the document.

## Actual limits

- Native word-segment timings are estimates, not forced alignment or guaranteed
  phoneme boundaries. Arabic dialect, technical names and code switching still
  require listening and review. Uncertain segmentation retains low confidence;
  it is never replaced by evenly distributed timing.
- Local analysis currently requires macOS Apple Silicon. Other platforms retain
  normal editing/playback/export; the model preparation reports unsupported use.
- Internal target regions require prepared shared-renderer alpha coverage.
  Every proposed stroke is sampled at intervals of at most one canvas unit and
  checked against the entire target's lettering, neighboring ink and enclosed
  fills. Unknown/undersampled coverage permits whole-element protection only.
  This verifies clearance, not whether the model selected the right concept.
  Existing user accents remain intact and synchronize as original graphics.
- A source footnote that is not clearly spoken can have a low-confidence link.
  A valid draft is not a promise that every semantic choice is artistically
  correct; the audible preview and explicit review remain required.
- Cached transcription currently includes absolute clip placement: moving a
  recording invalidates that cache. Local rescheduling, pins and timing edits
  do not repeat transcription or visual linking.

## Validation artifacts and reproduction

Local recordings, projects, models and generated videos are intentionally kept
outside Git in `artifacts/scene-sync`. Hosted uses an independent copy from the
currently open project's saved file; `hosted/source-manifest.json` records the
original hash. `hosted/initial-review.json` records real native recognition and
account-backed visual linking. `hosted/final-review.json` reuses that exact
transcript/vision evidence for deterministic scheduling/render validation.
`hosted/sync-preview.mp4` is an audible 960×540 / 24 fps review export using the
production renderer and audio mixer. It includes the existing closing transition.
`hosted/synchronized.mbsketch` is editable and preserves the original artwork.

Run focused policy/controller/widget tests and `numeric_field_validation_test`.
Native replay requires `NATIVE_EXPORT_TEST`, `SCENE_SYNC_REVIEW`,
`SCENE_SYNC_USE_EVIDENCE`; add `SCENE_SYNC_RENDER` to export the full preview.
Fresh visual analysis instead needs the existing account home via
`SCENE_SYNC_ACCOUNT_HOME`. Evidence replay rejects a changed transcript identity.
The real project test also applies and verifies one complete Undo/Redo.

`integration_test/scene_sync_native_test.dart` checks the production helper and
FFmpeg inside an independently identified macOS sandbox, then plays the prepared
draft with native audio. Its frame collection pumps continuous frames while
sampling opening, detailed drawing and app/arrow sections. The first short
collection was insufficient and is retained only as a contended diagnostic.

The performance-only fixture is generated with `SCENE_SYNC_FIXTURE` using
`scene_sync_performance_fixture_test`: 96 distinct 240-segment drawings, bilingual
text, 12 normal SVG accents, real narration and drawing audio. This is a rendering
stress fixture, not a semantic-quality demonstration. Matched baseline/after
audits use the same project and `tool/profiling/run_audit.py --timeline --project`.
Baseline source is the pre-feature Git commit, isolated from user edits.
## Acceptance evidence — 2026-10-11

The table below records the initial 0.8.133 implementation. The subsequent
0.8.134 direction/clearance refinement has separate local evidence in
`artifacts/scene-sync/acceptance-v2.json`; initial measurements must not be
presented as measurements of the updated dialog with the hand loaded.

The frozen source passed 1,573 full-suite tests with native export enabled; two
fixture-gated tests were exercised separately. All 31 focused tests passed,
`flutter analyze` reported no issues, the release catalog check passed, and the
macOS Release build succeeded (189.8 MB). No source was pushed or released.
The original saved project SHA-256 remains unchanged.

Real Hosted recognition and account-backed visual linking took 87,932 ms and
produced 430 word segments and 20 element links. The final replay validates
scheduling, preservation and one complete Undo/Redo. One nonblocking footnote
link still requires human review. The full audible export is 198.375 seconds,
including the existing closing transition.

Matched native Profile playback samples on the same Mac are shown below.
Build and raster numbers are milliseconds at the 99th percentile. Heap and RSS
are MiB after the same timeline playback-switch phase and explicit GC.

| Fixture | Build before → after | Raster before → after | Dart heap before → after | RSS before → after |
| --- | --- | --- | --- | --- |
| Hosted, 20 graphics and three recordings | 3.258 → 3.268 | 2.237 → 3.266 | 146.35 → 146.65 | 636.41 → 641.11 |
| 109 graphics, detailed paths, accents and audio | 3.960 → 3.597 | 2.878 → 2.625 | 67.34 → 67.60 | 497.72 → 498.06 |

These playback samples had no build or raster budget misses. Hosted's raster
sample increased by 1.029 ms; this is reported as observed variation, not an
improvement. The broader audit still contains a single cold-build budget miss
before and after, and one large-fixture timeline-interaction miss after versus
three before. It does not establish that every workload is free of stutter.
RSS includes native/GPU allocator pools; main-isolate GC excludes worker heaps.

The new synchronization dialog was separately measured with real audio and
continuous rendering at three narrative sections: 746 frames, build p99
2.384 ms, raster p99 5.200 ms, worst raster 15.989 ms and zero budget misses.
Its first continuous run had one 69.505 ms raster outlier; both reports are
retained. The repeat performed real uncached sandbox speech inference on an
eight-second excerpt in 2,177 ms and recovered 20 word segments. Its earlier
cached run took 25 ms. Preview RSS decreased from 535.7 to 527.2 MiB during this
bounded run; this alone is not evidence of absence of leaks.

A separate owned inference-child probe, with PCM already decoded and cold model
load, took 1,795 ms. macOS `time -l` reported peak resident size 804.44 MiB and
peak footprint 852.19 MiB. These native inference values are separate from the
editor's Dart heap and do not attribute Metal allocation ownership precisely.

Complete values, environments, preserved outliers, limitations and artifact
paths are in the local `artifacts/scene-sync/acceptance.json`. Baseline source is
commit `b286ddfae1809257d58aa726a33809aa6a3f3fd4`; the temporary baseline worktree
was archived after its measurement report was copied to the task artifacts.

## Further educational illustration scope

The owner also requests optional AI-proposed explanatory content when narration
benefits from a new relation, mini-example or supporting illustration. This is
separate from the currently implemented pen-accent generation. A future content
proposal must include its spoken evidence, pedagogical reason and dependencies,
remain editable/rejectable in preview, preserve all original artwork, and use the
same ordinary-graphic commit/Undo/render/export paths. Reuse Script Studio's
artwork generation and validation rather than allowing the timing linker to
silently invent or replace approved artwork. This document records the requested
extension; additional explanatory artwork is not yet implemented or validated.
