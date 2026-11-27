# Initial home scrolling — 0.8.140+205

## Report and diagnosis

The owner reports a small delay on the home page immediately after the opening,
followed by normal scrolling. HomePage already composes shared WelcomeHeader,
HomeBrand, RecoveryBanner and RecentProjects widgets. Project actions/history
remain in RecentProjectsCubit; widgets send intent. The visual list is a Wrap,
but recents are capped at eight and measured build/raster work did not explain
the largest cold frame spans. No speculative layout rewrite was adopted.

Visible ProjectPreview widgets start derived thumbnail preparation. The shared
ProjectPreviewService serializes requests, resolves revision/source, builds a
ScenePlan using ArtworkStore and draws with DoodleRenderer. Initial detailed SVG
loads can monopolize the UI isolate between ordinary frame callbacks. Previously
neither the complete job nor the individual artwork loads yielded to scrolling.
The same widgets then reuse their images/cache on the warm pass.

## Narrow change and ownership

- The preview service yields to animation frames and the event loop before an
  uncached request, each independent shared artwork load and PNG rasterization.
  It retains the exact shared planner/renderer, source/revision validation and
  eight-entry derived-byte cache. Valid cache hits bypass the idle gate.
- The existing shared preview widget sends scroll-position intent to this service.
  Direct wheel updates are covered even when no animation ticker runs. One quiet
  timer serves the page's cards; event generations avoid per-card/per-frame timer
  churn. It waits 120–240 ms after the last position update. Closing completes
  waiting gates, cancels owned timers, skips queued jobs and releases owned artwork.
- The home artwork providers are warmed during the existing startup catalog stage.
  The framework owns their bounded cached images; opening-painter handles retain
  their independent final-frame disposal gate. Demo/editor-only launch skips this
  home preparation. No project mutation or persistence format changed.
- Linked file reading already uses the existing native background queue. Large
  import parsing now shares the same size-based compute policy as stored inputs;
  small inputs retain local parsing, and linked asset hydration, validation and
  safe cached fallback remain unchanged.
- UI scheduling remains in the preview service, outside presentation rebuilding.
  No thumbnail analysis runs on every animation frame. The widget callback only
  reports input/checks whether a preview needs loading. No universal manager,
  duplicate renderer or renderer-wide refactor was introduced.

This is **cooperative scheduling, not background-isolate rendering**. dart:ui
resources still use their established owner; an individual synchronous SVG load
cannot be interrupted halfway through. Quiet-time preparation is intentionally
postponed during scrolling, rather than hiding the cost in a longer splash.

## Matched native Profile evidence

Seven actual recent-project first-visible-scene snapshots were extracted read-only
into a private ignored QA fixture (23, 18, 15, 25, 25, 5 and 26 graphics; 68,863,410
UTF-8 bytes). Artwork/settings are retained; narration, other scenes, native
bookmark/file reopening and the original preferences transport are outside this
thumbnail workload. The independently identified QA host uses actual production
startup/HomePage; the before variant uses a source copy with the original service
and preview widget. The original application/preferences/projects are not written.

The accepted wheel comparison routes framework PointerScrollEvent through the
actual widget hit-test path with equal input count/distance. Every pass continuously
moves across the whole extent, then returns. A warm pass starts after all seven
preview requests settle. No unrelated SDK/test workload ran in the sample windows.
This is framework wheel-input verification, not physical trackpad/mouse acceptance.
Frame phase tags use the delivery callback, so boundary attribution is approximate.

| Measurement | Before | After |
| --- | ---: | ---: |
| Ready handoff | 2,341 ms | 2,351 ms |
| Cold maximum total frame span | 250.992 ms | 30.835 ms |
| Cold total spans above 16.667 ms | 8 | 1 |
| Cold total spans above 8.333 ms | 13 | 2 |
| Cold build median / maximum | 0.084 / 21.286 ms | 0.368 / 8.734 ms |
| Cold raster median / maximum | 0.368 / 7.854 ms | 1.386 / 10.343 ms |
| Warm maximum total frame span | 5.533 ms | 4.897 ms |
| Warm spans above 16.667 ms | 0 | 0 |
| All thumbnails settled from startup | 12,809 ms | 16,169 ms |
| End RSS | 818.58 MiB | 827.28 MiB |

The improvement is input responsiveness, not reduced total thumbnail work or
faster thumbnail readiness. The after run paints more of the requested scrolling
frames; the build/raster medians do not establish lower per-frame cost. New images
may retain their existing placeholder until input settles. There remains a cold
30.835 ms frame; no universal zero-jank or fixed FPS claim follows. The single RSS
snapshot rises about 8.7 MiB; it is not evidence of a leak or proof of leak freedom.

An earlier animated-scroll probe showed 256.452 -> 36.800 ms maximum cold span
before the final wheel gate/artwork warmup. An early wheel probe held at the scroll
boundary and mixed idle thumbnail work into the cold interval; its logs are kept
as diagnostics, not used as the accepted continuously moving comparison. The first
harness selected TextField's horizontal scroller (zero extent); that attempt is
also retained as invalid evidence. No production change was justified by it.

A separate native before/after shared-renderer check generated previews for all
seven snapshots: **all seven PNG byte sequences match exactly**. This verifies
approved output despite the changed scheduling. The original projects were not
regenerated or overwritten.

### Full linked-project workload on the final source

All seven saved recent-project files were copied byte-for-byte into the independent
QA host's sandbox, with original/copy SHA-256 equality recorded. File sizes range
from 2,326,224 to 99,668,280 bytes. The production native file bridge and importer
reopen these complete files, including non-preview scenes and embedded audio;
the host renders their first visible scene as usual. Original files and preferences
remain untouched. This workload includes native string transport and project
parsing; it excludes original preference transport, narration playback and physical
input. The source/prewarm/quiet gate is identical to the final implementation.

| Measurement | Before | After |
| --- | ---: | ---: |
| Ready handoff | 2,391 ms | 2,431 ms |
| Cold maximum total frame span | 517.227 ms | 31.049 ms |
| Cold total spans above 16.667 ms | 9 | 1 |
| Cold total spans above 8.333 ms | 16 | 2 |
| Cold build median / maximum | 0.084 / 24.026 ms | 0.368 / 12.798 ms |
| Cold raster median / maximum | 0.3795 / 9.321 ms | 1.306 / 9.262 ms |
| Warm maximum total frame span | 6.162 ms | 6.159 ms |
| Warm spans above 8.333 ms | 0 | 0 |
| All thumbnails settled from startup | 15,583 ms | 18,718 ms |
| End RSS | 1,326.50 MiB | 1,301.55 MiB |

This is the primary acceptance comparison. Both variants receive 180 equal wheel
events across the same 542.340449-pixel extent in each pass, with no parallel
test/build work during sampling. The cold samples contain 184/199 delivered
frames and warm samples 197/200. Preparation takes about 3.1 seconds longer as
scroll input receives priority. One 31.049 ms cold span remains; the result does
not promise zero stalls. The approximately 25 MiB lower end RSS is one observation,
not a repeated-run memory/leak result. Logs and parsed results are retained in
`artifacts/home-scroll/linked-summary-final.json` and the independent host's
`home-linked-before-profile.log` / `home-linked-after-profile.log`.

## Regression protection and remaining acceptance

New tests retain pre-existing layout/actions/search coverage across Arabic/English,
light/dark, Classic/Reference and narrow/wide widths. They add deferred-work/close,
cache-hit/revision, wheel-without-ticker/one-timer, timer cancellation and artwork
provider warmup checks. Existing recent-project reorder, Undo, errors and startup
composition/transition checks remain intact. A `home-cold-scroll` contract is
registered in the permanent regression catalog.

The rejected initial Priority.idle strategy hung a fake-clock widget test; a later
uncancelled event-turn timer failed teardown. Both diagnostics are preserved.
The final strategy owns/cancels its timers and passes those unchanged widget cases;
no test was weakened or skipped to adopt it.

All seven actual recents have saved file paths (roughly 2.3–99.7 MB). The initial
thumbnail-only probe deliberately excludes this reread. The first full-suite
continuation was stopped and retained before extending linked-import parsing;
it is not accepted as final validation. The full-file native comparison above
completed on the final source; the restarted suite and Release build are tracked
separately in the acceptance record.

Final source validation completed:

- `flutter analyze --no-pub`: no issues.
- Home/startup focused tests: 60 passed; linked-import focused tests: 27 passed.
- Permanent regression contract execution: 246 passed, two existing opt-in skips;
  regression gate Python tests: seven passed.
- Full sequential suite with `NATIVE_EXPORT_TEST=true`: **1,640 passed**, three
  existing opt-in skips (38 minutes 12 seconds). No test was weakened for this fix.
- macOS Release build succeeded. Built Info.plist confirms **0.8.140 / 205**.
- Release catalog consistency and `git diff --check` succeeded. Validated source
  hashes match the frozen manifest after the complete suite and build.

Detailed automated/build status is recorded in `artifacts/home-scroll/acceptance.json`.
An additional native Arabic home-page capture completed after validation with all
seven complete linked-file copies resolved. The Flutter route image is retained at
`artifacts/home-scroll/home-final-0.8.140.png`. This independent host seeds reduced
first-scene recent metadata and clears its own recovery state; card scene counts
and the absent recovery banner therefore are QA inputs, not changes to real data
or production UI. It is a render-boundary capture, not an OS/physical-input check.
Physical input feel and differing machines/modes remain separate acceptance;
measurements above are native Profile samples, not a blanket Debug/Release promise.
No push, tag or release publication is authorized or performed in this task.
