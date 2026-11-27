# Timing edit performance — 0.8.138+203

## Scope and measured causes

An element delay/duration edit previously rebuilt every scene through `ProjectPlan.build`, loaded even unchanged artwork keys, parsed reveal metadata again, and recreated scene-plan identities. Reference containment paint ordering could then probe vector masks again. Filmstrip jobs remained queued for the old plans, so a fast edit could continue producing thumbnails that were no longer useful.

The editor now supplies its last compiled plan to the shared planner. Unchanged scene objects retain their compiled plan; changed scenes reuse artwork/reveal data only when the owning store, entrance policy and artwork content agree. Start times, duration, cameras, transitions and current graphic metadata still come from the new document. Resolved paint ordering is rebound only when source order, artwork, placement and compositing metadata remain equivalent. Duplicate IDs conservatively avoid ambiguous reuse. Disposed stores cannot lend resources.

The timeline retains thumbnails for valid scene plans/settings and retires obsolete queued jobs before rendering. An in-flight image is discarded and disposed when its job becomes obsolete. This is editor-owned temporary cache state; document ordering, persistence and Undo/Redo remain unchanged. No second timing/order model or unbounded new cache was introduced.

## Native comparison

Evidence lives in `artifacts/performance/timing-edits/`: `before.json`, three subsequent runs (`after.json`, `after-repeat.json`, `after-final.json`), source manifests, fixture template, reproducible local wrapper, and `general-native.json`.

The independently identified macOS Profile runner mounts the production editor. Each fixture receives 90 two-update delay gestures in three batches, then Undo/Redo reachability checks. Inputs: an independent Hosted copy (20 graphics), a real larger scene (109 graphics with narration/emphasis), and a synthetic 360-vector project over three scenes. Each before/after run uses the same fixture order, viewport and scenario. There were no concurrent test/build commands during native sampling. A pre-existing runner process was preserved. The final run uses the final production source; a prior broad audit differs only in equivalent reveal-expression simplification and a private method rename.

| Fixture | Before edit-to-ready median / P90 | Final median / P90 | Sampled live RSS peak before / final |
| --- | --- | --- | --- |
| Hosted, 20 graphics | 55.106 / 61.851 ms | 25.044 / 26.563 ms | 2058.1 / 1307.5 MiB |
| Larger real scene, 109 graphics | 24.735 / 26.321 ms | 24.829 / 26.397 ms | 2084.3 / 1091.0 MiB |
| Synthetic, 360 graphics | 23.866 / 26.497 ms | 24.526 / 26.614 ms | 1831.3 / 772.3 MiB |

Hosted's subsequent medians were 25.091, 24.917 and 25.044 ms. The larger fixtures do not show a meaningful end-to-end latency improvement in this harness. The final 360-element median is 0.660 ms higher than baseline; polling/frame pumping is included, so this is not an isolated planner-cost measurement. It is reported rather than hidden as an improvement.

Final delay-edit frame samples: Hosted had no missed build/raster budgets; the 109-element fixture had one raster sample at 16.369 ms; the 360-element fixture had one build sample at 16.733 ms. Earlier subsequent runs also contain scattered 16–18 ms build/raster peaks, retained in the raw reports. Average build times for the final run were about 5.98, 5.19 and 5.42 ms, versus 5.63, 5.15 and 4.71 ms before. This does not establish that every UI rebuild became faster or that all intermittent stutter disappeared.

RSS includes native/GPU allocator pools and all previously loaded fixtures; main-isolate post-GC heap/external samples are recorded separately. Lower sampled RSS does not prove a leak was removed, represent a continuous peak, or isolate the cost of a single feature. Native audio storage/memory costs remain as documented by the audio-leveling feature.

## Broader native workflow

`python3 tool/profiling/run_audit.py --timeline --project artifacts/scene-sync/hosted/hosted-source.mbsketch` opens a byte-identical staged copy and retires only newly launched owned processes. It passed opening/reopening projects, selected-element dragging, zoom, playback, timeline navigation/pan/fit/height changes and repeated playback-intent switches. Timeline operations verify unchanged source identity and a clean document.

The sampled drag, zoom, playback, four timeline batches and playback-switch phases had no missed frame budgets. A separate cold-open dense-detail fixture (306 elements, about 2.87 MB) had one 30.379 ms build frame. The largest element-count fixture (1510 elements) opened to paint in about 1.93 seconds; the dense-detail fixture in about 2.29 seconds. Cold artwork compilation remains distinct from warm timing edits. These are bounded Profile observations, not physical keyboard/pointer latency, Release-device guarantees, overnight leak testing or a matched cold-start improvement claim.

## Regression validation

Focused coverage passed 44 tests: incremental/full intermediate preview and export pixel equality, unchanged scene/artwork identity, changed artwork, geometry/compositing invalidation, hidden/new/reordered and duplicate-ID elements, entrance/store invalidation, disposed owners, camera/hold/transition timing, cancellation, persistence round trip and exact Undo/Redo. Existing actual timing-field workflows cover Arabic/English input, selection, focus, clamping and history; filmstrip tests cover bounded images, old-job cancellation and retained valid thumbnails.

Final validation passed: 1623 full-suite tests, with three existing optional artifact/review guards skipped (`AUDIO_LEVELING_REVIEW`, `SCENE_SYNC_FIXTURE`, `SCENE_SYNC_REVIEW`); 08:46, exit 0. Analysis had no issues, release-catalog and whitespace checks passed, and macOS Release 0.8.138+203 built successfully (190.2 MB). Details and logs are retained in `artifacts/performance/timing-edits/acceptance.json`. No Push or Release is authorized by this audit. User projects and existing unrelated changes remain preserved.
