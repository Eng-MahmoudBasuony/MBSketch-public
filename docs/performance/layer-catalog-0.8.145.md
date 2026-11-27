# Layer catalog / waveform paint review — 2026-10-12

Scope: derived layer catalog and focused-text shortcut protection, followed by
waveform paint isolation. No document ordering, timing, audio mixing, export,
asset or history algorithm is replaced. Raw logs and copied native binaries are
retained in `artifacts/layer-catalog-refactor`.

## Method

Same Mac, Profile QA app using production EditorWindow and a private copied
Hosted project. 20 original detailed graphics; 200 expands the same detailed
scene ten times, preserving the previous benchmark's overlapping layout. This
is a bounded stress fixture, not a typical authored large scene. Each size has
2 seconds warmup; 50 selection/reveal, 24 timing, 24 order, 24 batch and 24 draft
operations separated by 80ms. Explicit VM GC before/after each size. No tests or
builds run during these phases. CPU diagnostics run after measured phases.

Waveform comparisons have two separate runs per binary. Their only production
source difference is AudioWaveform paint isolation/invalidation. Same keyboard
fix and catalog in both. Original/candidate UI screenshots are tested separately.
Command-to-first-raster measures submitted application work, not physical-input
to-screen latency. Draft phases calculate choices and force frames; they do not
mount the move dialog, so their latency is not dialog latency. Frame budget counts
use 16.667ms per UI/raster component; that is not a promise of 120Hz or zero delay.

## Matched waveform comparison

Values below are **both runs**, milliseconds, not pooled or selected best values.

| Scene / operation | Before build P95 | After build P95 | Before maximum build | After maximum build |
|---|---|---|---|---|
| Hosted selection | 2.820 / 2.964 | 2.737 / 2.877 | 4.090 / 6.270 | 5.779 / 4.422 |
| Hosted timing | 5.078 / 4.982 | 5.234 / 5.070 | 7.846 / 7.666 | 9.150 / 8.103 |
| Hosted order | 5.754 / 5.600 | 5.037 / 4.830 | 23.295 / 16.804 | 12.700 / 16.594 |
| Hosted batch | 5.005 / 5.182 | 5.144 / 5.152 | 17.598 / 15.327 | 13.669 / 6.863 |
| 200 selection | 3.424 / 3.342 | 3.513 / 3.191 | 11.518 / 12.374 | 9.774 / 12.212 |
| 200 timing | 5.314 / 5.226 | 5.314 / 5.223 | 6.747 / 6.600 | 7.225 / 6.896 |
| 200 order | 6.321 / 6.299 | 6.210 / 5.869 | 19.876 / 21.933 | 17.293 / 12.254 |
| 200 batch | 5.204 / 5.183 | 5.105 / 5.111 | 17.261 / 19.355 | 9.863 / 19.070 |

Removing proven unnecessary waveform work improves order P95 and some initial
order/batch outliers. It does **not** eliminate all tails: 200 order reaches
17.293ms in run 1 and batch reaches 19.070ms in run 2. Timing P95/raster results
have small mixed differences; do not claim a general speedup for every action.
Actual raster P95 values and command/first-raster distributions remain in the
comparison JSON. Additional long-session/physical interaction measurements are
not implied by these finite phases.

Post-GC Dart heap stays approximately 710.4MB (20) / 712.4MB (200). Differences
are around tens of KB; the source contains large private encoded fixture/history
strings. RSS varies approximately 1.7–2.8GiB and includes native/GPU allocator
pools; lower candidate RSS alone does not prove a leak fix or normal-project RAM.
Two runs do not establish long-session growth. Owners remain one layer workspace,
list and panel Cubit; move drafts are released after their phase.

## Catalog extraction and discarded experiment

The catalog extraction comparison is separately recorded in baseline/candidate
logs. P95 build times remain similar (Hosted order 5.426→5.476ms, 200 order
6.302→6.072ms); both retain original ~18–21ms initial outliers. The extraction is
accepted on preserved contracts and clearer responsibilities, not a speed claim.

A compact-row widget-retention experiment introduced additional State/layout
without a consistent overall native gain (order P95 worsened 5.476→5.598ms and
6.072→6.443ms). It was rolled back, preserving its evidence and proposal. Existing
regressions and original artwork Futures remain unchanged.

Separately instrumented CPU/timeline diagnostics identify first order/batch
layout/build/mount work. One 200 batch trace has 12.644ms layout, nested 5.091ms
build and 3.315ms paint without overlapping GC. Waveform paint appears in CPU
samples. Instrumented runs are diagnostic and are not pooled into the comparisons.
A separate Release probe before waveform isolation also records a 19.297ms order
outlier; Profile mode alone does not explain all tails.

## Acceptance limits

No zero-lag claim. Remaining initial build/layout outliers are explicit. Shared
preview/export semantics, native input/save workflow, full tests, registered
regression execution and final Release validation require their own results;
benchmark completion does not establish those gates.

The final local candidate subsequently passes analyze, macOS Release, the full
native-export-enabled suite (1,735 passing tests, 3 existing opt-in review skips),
240 registered layer checks, 11 final focused checks and 47 registered Graphic/exit
checks. Native copied-project edit/Undo/Redo/save/reopen evidence is retained.
The physical Shift automation limitation and remaining measured frame tails are
still open; these automated results do not override the performance limits above.
