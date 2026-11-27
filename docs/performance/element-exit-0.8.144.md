# Element exit: local performance evidence

2026-10-12, macOS/Apple Silicon, native Flutter Profile, Metal Impeller. Evidence:
`artifacts/element-exit/performance-native-prepared.log` and `performance-prepared.json`.
The independent review runner uses actual Hosted artwork and the production
ScenePlan, ArtworkStore and DoodleRenderer. No audio analysis or planning occurs
inside frame painting. No tests/builds ran during the accepted measurement.

## Matched workload

Three alternating no-exit/exit pairs per size; same assets, rendering size and
settings. Twenty original graphics; 200 graphics arranged as ten scaled Hosted
panels so all are visible rather than hidden under duplicate artwork. All elements
are already drawn. Exit-enabled runs fade every element simultaneously, exercising
many more active exits than the normal reference-card workflow. Each phase warms
for two seconds, requests GC outside measurement, then records four seconds of
actual native FrameTiming, followed by a reporting wait. The preview is a dedicated
canvas; it is not a measurement of every editor interaction or narration playback.

The earlier overlapping 200-element run, the pre-preparation-change tiled run,
and the failed ownership harness are
retained separately. They are not substituted for the accepted visible-panel run.

| Graphics | Mode | Median of 3 build P95 | Median of 3 raster P95 | Worst raster frame |
| --- | --- | ---: | ---: | ---: |
| 20 | No exit | 0.784 ms | 3.588 ms | 4.053 ms |
| 20 | All fading | 0.821 ms | 3.533 ms | 4.538 ms |
| 200 | No exit | 1.196 ms | 3.467 ms | 4.952 ms |
| 200 | All fading | 1.387 ms | 3.441 ms | 4.499 ms |

Run-to-run variance is visible in the raw data; these values do not establish that
adding fades makes drawing faster or that every input has identical cost. The result establishes no material regression
in this bounded workload. Across 5,766 recorded frames, no measured build or raster frame exceeded 16.67 ms
(or 8.33 ms); retain raw maxima and counts rather than claiming universal zero lag.

## Preparation and memory

Warm preparation: roughly 47–54 ms for 20 elements and 482–542 ms for 200; the
initial uncached preparation took about 3.0 seconds. These preparation samples
recreate all graphics and omit a previous ScenePlan; a normal element draft
reuses the document plan and unchanged artwork as covered by regression tests. These are asynchronous
ScenePlan completion times before playback, not frame cost or evidence that every
preparation step runs off the UI thread. Existing shared artwork planning is reused;
this feature does not introduce analysis during playback. A cached draft is reused
until its inputs change.

After-GC Dart heap is about 640 MB in this deliberately large project fixture,
including the retained full multi-scene project in the runner. Twenty-element
exit/no-exit differences are tens of kilobytes, and the 200-element enabled state is
about 90 KB larger than its corresponding baseline. Across the three repeated
200-element exit runs, after-GC heap stays within about 6 KB. RSS fluctuates around
1.50–1.52 GiB; it includes native/GPU allocator pools and the large QA fixture. RSS
alone is not a Dart leak diagnosis. This bounded observation is not proof about
unlimited editing sessions or unrelated previously reported layer-selection tails.

## Scope and remaining contracts

Actual Arabic Hosted dialog preparation/play/fade/slide and private save/reopen
were exercised. Automated Arabic/English large/small-window tests cover cancel,
invalid inputs, stale sessions and single Undo/Redo. Encoded MP4 tests compare
intermediate/final frames, including imported raster content, with shared preview.
The wider layer interaction audit and refactor remain separate tasks and require
owner approval before refactor begins. The local build is not a published release.
