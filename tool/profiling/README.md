# Native editor performance audit

## Text operation audit

`python3 tool/profiling/run_text_operation_audit.py --output artifacts/refactor-text/after.json`

The isolated macOS Profile runner opens the production text dialog and changes
its presentation controller programmatically; it does not simulate native typing
or replace the dialog/preview/artwork loader. Three repetitions each create three
texts and perform nine edits plus three cancellations, covering English, Arabic
and multiline mixed text. It records preview readiness (including the existing
220 ms debounce), Apply-to-operation completion and editor readiness, actual
build/raster frame timings, a 16 ms event-loop pulse, sampled RSS, and main-isolate
heap/external memory after GC between repetitions and after disposal. Dialog
closing transitions are allowed to finish before the next request. Preferences
are in-memory and all project content is synthetic. Compare the same template,
viewport, SDK/device and Profile mode without concurrent builds/tests. This is
not native typing latency, a low-resource-device measurement or an exhaustive
cache/engine audit. Output-overwrite and owned-process cleanup guards are tested
in `test_text_operation_audit.py`. Add `--large` for a synthetic project with
1,200 existing vector elements. Raw frame records include the display refresh
reported by Flutter and deadline counts at its corresponding frame budget.
`--comparison` runs the comparison-only audit: 0/500/2,000 format runs,
12 MiB padded embedded font payload, shared and independently equal strings,
two target checks per operation, five batches of 50 pairs, VM allocation counters
and retained heap. Controlled probes retain two JSON outputs and subtract a
zero-run control; raw VM counters include client/GC overhead and are not exact
operation allocation totals. It does not decode fonts or render those fixtures.
See `docs/refactoring/text-operation.md` for matched results and limitations.

Run from the repository root on macOS with the current Flutter SDK:

```sh
python3 tool/profiling/run_audit.py
```

The generated runner has a separate bundle identity, an in-memory preferences implementation and temporary synthetic saved files. It uses the production editor, importer and renderer. It never opens or rewrites user projects. Production dependencies and application plugins are unchanged; SDK integration-test dependencies belong only to the ignored runner. Its local VM-service client and temporary fixtures are disposed in `finally` blocks.

The driver writes `artifacts/profiling/editor-profile.json`. Preserve each report before rerunning. `watchPerformance` records actual native Profile build/raster FrameTimings. The runner samples process RSS and the main-isolate heap after explicit GC between phases, never during the frame samples. A 1.5 GiB RSS guard bounds the distinct-project stress loop.

Coverage: full editor initialization; four saved-project sizes including dense SVG paths, an embedded raster and mixed Arabic/English text; eight reopen cycles of the same project; eight distinct projects; selected-element dragging, viewport zoom and preview playback; editor disposal. The largest fixture has 1,510 graphics over five scenes. No file-dialog waiting time is included. Initialization excludes process bootstrap and driver connection. Linked audio and external-asset import, export throughput, worker-isolate retained heaps, overnight sessions and arbitrary real-world projects need separate measurements. Profile includes test-harness overhead and is not a Release end-user latency guarantee. RSS includes native/GPU allocator pools; explicit GC perturbs phase boundaries. Stable samples cannot prove absence of every memory leak.

The generated project is excluded from the root analyzer because it owns its own dependencies. Production source and tests remain analyzed normally.

Optional CPU samples: append `--dart-define=MBSKETCH_CPU_PROFILE=true` to the drive command. The SDK VM service `getCpuSamples` records compact summaries for the sixth distinct-project open and playback. Retrieving CPU samples allocates VM-service JSON and perturbs memory: use default runs (CPU capture disabled) for memory/frame comparisons. Main-isolate samples exclude background compiler isolates.

Optional focus/range audit: append `--dart-define=MBSKETCH_FOCUS_PROFILE=true`. It adjusts and previews an unsaved visual focus draft, starts selected playback directly, opens the production range settings and samples a looping dense scene with and without a saved focus effect. Both fixtures have identical artwork, duration and playback bounds. Four additional loop batches, eight workspace open/motion/cancel cycles and eight project switches sample retained memory, followed by editor disposal. The report includes actual wrap counts, not an assumed number of loops. Synthetic fixtures and harness overhead limit conclusions; see `docs/performance/visual-focus-0.8.107.md` (and the earlier `docs/performance/focus-segment-0.8.106.md`).

Optional timeline audit: append `--dart-define=MBSKETCH_TIMELINE_PROFILE=true`. It loads 18 scenes with embedded narration and drawing audio, warms waveforms, then measures four batches of scene fit/navigation, pointer-anchored viewport zoom, pan and panel-height changes. Each batch verifies unchanged source identity and clean document state before recording GC/RSS. `--dart-define=MBSKETCH_TIMELINE_REVIEW=true` adds a 60-second native UI review pause after sampling. The pause is excluded from frame metrics. Preserve the report before rerunning; see `docs/performance/timeline-workspace-0.8.108.md` for results and limits.

The wrapper accepts `--timeline`, `--focus`, `--cpu` and `--review`, prepares the runner and always cleans up only newly launched processes of its exact isolated executable. Pre-existing runner instances and the production app are preserved. A bounded TERM attempt falls back to KILL if the retired test process remains alive. This also runs on audit failure. Ownership guards are covered by `python3 tool/profiling/test_run_audit.py`. The direct Flutter commands/defines above remain available for custom sessions, whose process lifetime the operator then owns.

Optional real-project audit: `python3 tool/profiling/run_audit.py --timeline --project /absolute/path/project.mbsketch`. The wrapper bundles a byte-identical local copy into the isolated runner so its sandbox does not read user folders. It removes staging and the copied build-bundle asset and restores the runner catalog after the audit, including failures. The original document is never written. Use projects with embedded assets; missing linked files are reported as audit failures. Reports stay in ignored local artifacts. Timeline sampling now also exercises repeated playback-intent changes, play/pause and seeking using the same full compiled project.

## History capacity audit

```sh
python3 tool/profiling/run_history_audit.py --output artifacts/refactor-undo/history-after.json
```

The history-only template mounts the production editor in the existing isolated macOS Profile runner. It never reads user projects/preferences. Three repetitions each use a fresh synthetic 360-SVG/three-scene project and 600 two-update gestures, sampled in three frame batches. It records undo/redo reachability, end-gesture commit time, edit-to-ready latency, sampled live RSS and main-isolate heap/external/RSS after explicit GC outside frame batches; then checks load/reset and editor disposal. The helper reuses the existing ownership-checked runner retirement and refuses to overwrite an existing report. Compare the same template/SDK/device/build mode/viewport before and after; run without other test/build commands during frame sampling.

Programmatic gestures and the harness readiness delay are not native input-latency measurements. Sub-microsecond history timings may round to zero. Sampled RSS is not a continuous peak or a separate native/GPU allocation measure. Three within-process repetitions show variation but are not independent device trials or proof of no leaks. No native foreground/manual visual review is implied by a passing integration run. See `docs/refactoring/undo-history.md` for the measured limits and results.


## Gesture load lifecycle audit

`python3 tool/profiling/run_history_audit.py --lifecycle --output <new-report.json>`

The isolated native Profile runner uses the production editor and Cubit with
synthetic 80-vector projects only. Three repetitions each perform 20 project
switches while a Cubit gesture is unfinished, record late-end history pollution,
then check an ordinary two-update gesture with one-step Undo/Redo. It samples
load-to-ready polling, end timing, actual frame times within the loop, and
main-isolate heap/external/process RSS after GC outside frame sampling. This is
programmatic lifecycle measurement, not an original file-picker or physical
held-pointer race. End timings near clock resolution are not a speed-up claim.
The routine intentionally clears test history before measuring ordinary
gestures; retained-memory samples therefore measure repeated-loop behavior,
not the isolated lifetime of a stale snapshot. No UI/rich-text/SVG audit is
repeated. See `docs/refactoring/gesture-load-lifecycle.md`.

## Preview startup memory validation

`python3 tool/profiling/run_preview_start_audit.py --checkout /absolute/separate/qa/checkout --output <new-report.json>`

The checkout must be separate from this production repository. The helper adds
an observation-only disposal sink to that QA copy, recording the existing
cleanup Futures without adding/reordering calls or changing their ownership.
The current checkout is refused. Restore the QA source before another invocation;
an already installed observer is refused. Both reference and candidate must use
identical instrumentation, fixture, device, viewport and Profile mode.

The isolated runner uses three synthetic scenes, 36 vectors and the unchanged
repository pencil WAV, with in-memory preferences. Cold start is separate; six
batches of 12 scope/loop/play/pause/seek/resume/end cycles record individual
frames, GC main-isolate heap/external/classes, process RSS and lifetime max RSS.
GC and VM allocation-profile queries occur outside frame collection; the queries
and retained frame reports have their own allocation cost.

Schema 2 separates immediately after unmount/dispose, after all observed cleanup
Futures finish (30-second timeout) while references remain, and three samples
after dropping window/editor/project references. WeakReference checks and live
class counts establish whether editor objects can be collected; RSS staying high
alone is not retained-object evidence. Artwork/audio cleanup is observed rather
than called a second time. Native GPU retirement and every unawaited platform
operation are not proven by completing those Futures.

`--memory-probe` holds the released runner for 30 seconds and prints its PID for
external `vmmap -summary`, after verifying the exact owned executable. Inspection
can perturb memory; footprint, RSS and region totals are different metrics.
The wrapper refuses output overwrite and retires only newly owned runner
processes in `finally`. Production widget/behavior tests remain separate.
See `docs/refactoring/preview-start-memory-validation.md` for schedule, practical
criteria, results and remaining verification; no production extraction is applied
by this tool.
