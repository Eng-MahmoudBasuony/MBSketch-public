# Drawing-order Profile preparation (not measured results)

`prepare_drawing_order.py` archives a committed reference into a fresh external QA directory. Without `--build` it only prepares source; with `--build` it runs pub/analyze/Profile sequentially and copies an immutable launch bundle. Neither path launches an application. Preserve each output and every failed attempt.

Use the same 300-graphic generated fixture on reference `8370cd8` and the frozen candidate. It must include a visible group; the existing layer-reveal fixture does (members 0/1). Both derive a 20-graphic first-scene project in memory, preserving IDs and the input fixture. Fixture objects/source maps remain retained throughout: post-drop evidence concerns editor tool references, not collection of all project content.

## Common comparison

Prebuild two independent reference and two candidate bundles. Run fresh processes R1/C1/C2/R2, one at a time, using `sample_layer_reveal.py` for external 100 ms whole-process RSS. Each process runs small then long, three mount/use/dispose/drop cycles per load. Actual recent-project consumer opens the project; artwork readiness precedes the three-second warm-up. The shared workload scrolls the actual layer list first/middle/last/first, changes the last element's delay through its field, and undoes, three times. This is identical on both versions and never opens the drawing-order mode. A separate `shared-reorder` interval then invokes the actual ReorderableListView.onReorderItem callback with displayed old index 0 and final new index count − 1, once per cycle. It asserts moving the last drawing ID first, waits for the corresponding plan-ready boundary, undoes, and asserts exact document/order/plan restoration. Its latency and frame histograms are reported separately from scroll/edit work; this covers the changed shared commit/policy path.

Frames are bounded 101-bin build/raster histograms scoped by Timeline timestamps, with a 300 ms batch drain, maxima and over-budget counts against the actual display refresh rate. They are received Flutter timings, not proof of every submitted/compositor frame. Main-isolate allocation/heap/external usage is sampled with GC outside timed work. External RSS includes native/GPU/process overhead; its sampled peak is a lower bound, and launch/readiness are not a startup benchmark.

The native status channel performs only the same single initial activation request as the proven layer-reveal harness. During timed work, a 200 ms guard observes active/key state, viewport, DPR and screen; it never requests focus or activation. A failure preserves the invalid attempt and stops without automatic retry. No build, test or manual inspection may overlap the measured process.

## Separate candidate-only draft exercise

Use `--draft` only on the frozen candidate, in separate processes and evidence groups. For each of the same loads/cycles, choose up to 100 elements through the actual draft controller/consumer, explicitly including a visible group, render the draft, preview through the existing preview entry point, stop and cancel, then begin a new draft, apply a changed order and undo. Assert document identity during draft/preview/cancel, group member order, result order after apply and restoration after Undo. This observes a new workload, not a like-for-like improvement over a baseline that lacks the feature. Native click/keyboard behavior is a separate functional QA gate.

## Cleanup and attribution

QA records the exact Futures returned by the original audio, startup-audio and artwork disposal calls (plus the original drawing-order close on the candidate). It invokes each original call once, in its original location/order, and does not await in production lifecycle code. Reversing the isolated text transformation must reproduce the original editor source exactly. The harness waits those same Futures after unmount, records a snapshot while its tool references still exist, drops them by returning from the helper, waits ten seconds, then records another snapshot. Timings callbacks are removed in `finally`. No second disposal is used.

Retained instance counts include drawing-order classes and existing layer/reveal/scroll owners. Counts or RSS alone do not prove leaks, complete collection, or allocator attribution. Compare live heap, external, RSS distributions/peaks and cleanup trends together; identify retained paths before assigning a cause.

## Acceptance and duration

No repeated material regression in the shared workload, and no progressively accumulating draft-owned resources over the short repeated scenario. A bounded tiny additional session allocation can be an expected organizational/feature cost; it must be reported, not called a saving. Correct order, Undo and untouched cancellation are required. Compare runs with identical frozen inputs/tools/environment. Retain outliers and failed attempts rather than excluding them by intuition.

Allow about 20–25 minutes for four common runs plus two candidate-only runs after all compilation is complete, including bounded readiness/setup. This estimate is preparatory; actual readiness or failure can shorten/stop the session. Do not begin a run that will not fit the authorized device window. Other platforms, constrained devices and long sessions are unverified by this macOS protocol.

The original four common preparations without `shared-reorder` are retained separately and are not used to claim that changed path was measured. Prepare four fresh common bundles from the revised common template. The previously prepared D1/D2 are retained for their separate unchanged draft workload; their earlier template hash is stated explicitly and they are never pooled into common comparisons. At that earlier preparation stage neither group had measured results; subsequent invalid attempts are preserved and excluded below.

Timing interpretation: `shared-reorder.elapsedMs` includes reorder, plan readiness, Undo and the second plan readiness, including the identical 16 ms readiness polling cadence. It is not reorder-only CPU time. Other scenario elapsed values include prescribed pumps, animation durations and the draft's 16 ms input cadence; they are scripted end-to-end durations, not individual input response latency or CUA control timings. Use actual build/raster distributions and the bounded workload completion/oracles alongside them. The 300 ms frame-batch drain is excluded from these stopwatch intervals.

## Explicit start correction after invalid preflight attempts

The initial R1 failed active/key readiness. A separate R1 ended successfully but is excluded because an initial native Window-menu action overlapped its first shared interval. Neither is comparative acceptance evidence. A terminal success/foreground guard does not prove absence of manual GUI contamination.

The corrected cohort uses one fresh private BEGIN route/nonce per immutable prepared bundle. Initial native Window-menu readiness and all AX inspection must finish before the external atomic BEGIN sender runs. The harness publishes `profile-start-ready.json` with exact bundle/PID/commit/route/nonce/path identity and waits; readiness never starts workloads automatically. The sender validates identity, fresh readiness, actual executable PID and private paths, publishes one complete non-overwriting BEGIN, and rejects duplicates. The harness consumes it once, records `start-accepted`, validates active/key and viewport/DPR/screen, then stabilizes for three seconds before mounting/timing. Missing, stale, mismatched or unstable starts fail closed. There is no GUI, activation or focus action after BEGIN until terminal completion/failure.

Prepare a fresh matched R1/C1/C2/R2/D1/D2 cohort using the same corrected template/preparer and fixture; preserve previous preparations and attempts independently. Old/native output evidence remains exact-source labeled. This only corrects QA readiness/work separation; it changes no production application or acceptance threshold.
