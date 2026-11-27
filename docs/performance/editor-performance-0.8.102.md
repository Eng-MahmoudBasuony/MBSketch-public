# Saved-project and preview performance — 0.8.102

## Scope and architecture

ScenePlan prepares at most four independent artwork requests per batch, then assembles GraphicPlan records in original source order. It reuses existing futures and keeps the shared preview/export timeline, geometry and artwork unchanged. An optional cooperative current-generation check stops superseded editor plans at batch boundaries; the already-started batch finishes rather than pretending that underlying SVG work was cancelled. Export builds use the complete default path.

Preview uses a window-owned ValueNotifier clock: ScenePainter subscribes through CustomPainter.repaint; only playback painting and the timeline controls update each tick. The rest of the editor, including the scene strip and layers, does not rebuild from the clock. Pause, seeking, snapshots and audio continue reading the same current time. The ticker and clock are disposed by their owner.

Artwork shutdown is idempotent, drains the cache futures it owns and rejects new loads, preventing later scene batches after close. Late or duplicate hand decodes dispose their images; codecs are released in finally. This does not replace project persistence, approved assets, undo, fonts or rendering.

## Native Profile comparison

Baseline: published 0.8.101, two native measurements recorded in the earlier audit. Primary baseline below is the production-import confirmation. After: native Profile, same synthetic files, production importer and editor, CPU sample capture disabled. The raw reports remain locally under artifacts/profiling.

| Fixture | 0.8.101 open until paint | 0.8.102 | Reduction |
|---|---:|---:|---:|
| 22 graphics / 1 scenes | 203.4 ms | 150.8 ms | 25.8% |
| 366 graphics / 3 scenes | 1715.2 ms | 649.5 ms | 62.1% |
| 1510 graphics / 5 scenes | 5369.9 ms | 1949.5 ms | 63.7% |
| 306 graphics / 3 scenes | 3286.0 ms | 2232.4 ms | 32.1% |

After eight distinct-project opens: 618–647 ms in this run, without the previously observed approximately 7-second final three loads. This does not establish the precise cause of the earlier slowdown: system load, thermals and accumulated VM work may also affect results. Same-project reopen remains 36–43 ms. Full editor mount remains about a quarter second; this excludes process/bootstrap/driver connection.

| Operation | Build p90 before / after | Raster p90 before / after | After build / raster budget misses |
|---|---:|---:|---:|
| selection_drag_frames | 29.02 / 4.92 ms | 13.64 / 4.34 ms | 0 / 0 |
| zoom_frames | 1.87 / 1.39 ms | 13.18 / 6.15 ms | 0 / 0 |
| playback_frames | 95.63 / 2.43 ms | 55.87 / 4.87 ms | 0 / 0 |

The earlier baseline playback build p90 varied from 27 to 96 ms between runs. The after run was approximately 2.4 ms, with no 60 Hz build/raster misses in the tested drag/zoom/playback windows. This is a workload measurement, not an all-project FPS guarantee.

## Memory and limitations

After the eighth distinct-project open: RSS after boundary GC 352 MiB, main-isolate heap 44.5 MiB. After interactions: RSS 369 MiB, heap 41.1 MiB. After editor disposal: RSS 302 MiB, heap 18.1 MiB. Process RSS high-water mark 373 MiB (baseline confirmation 386 MiB). Different process runs and allocator behavior mean RSS deltas are not a precise per-feature allocation saving. No monotonic leak was established in these bounded runs.

CPU sample retrieval allocates large VM-service JSON, so a diagnostic run is excluded from memory comparisons. The runner makes CPU capture opt-in and uses the SDK getCpuSamples RPC; it captures only the main isolate, not SVG compiler worker CPU.

Caches still reuse artwork for the editor lifetime; these tests do not establish an unlimited-session memory ceiling. One exceptionally large SVG can still dominate a batch. External linked audio/media, long sessions, very large rasters and full process startup need separate profiling. No arbitrary-input or no-leak guarantee is made.

## Regression verification

Focused tests verify out-of-order completion with ordered timing, hidden artwork exclusion, four-request concurrency, cancellation at batch boundaries and continued replacement builds, close during compilation, idempotent disposal, late/duplicate hand decodes and clock-listener removal. Intermediate preview raster output matches the unchanged shared renderer at four times. Full editor tests verify tick updates without reconstructing TimelineStrip, pause and seek, together with prior move/resize/zoom/delete/undo behavior. Actual editor captures were reviewed in Arabic/English at 800/1360 widths and both themes. Full sequential native-export tests, analyzer and universal macOS Release build are required before publication.

## Final-code confirmation

A second CPU-capture-disabled native Profile run included generation cancellation and final shutdown handling.

| Fixture | Open until paint |
|---|---:|
| 22 graphics / 1 scenes | 146.1 ms |
| 366 graphics / 3 scenes | 661.4 ms |
| 1510 graphics / 5 scenes | 1933.8 ms |
| 306 graphics / 3 scenes | 2272.9 ms |

| Operation | Build p90 | Raster p90 | Build / raster budget misses |
|---|---:|---:|---:|
| selection_drag_frames | 1.43 ms | 4.97 ms | 0 / 0 |
| zoom_frames | 1.56 ms | 4.92 ms | 0 / 0 |
| playback_frames | 2.19 ms | 3.73 ms | 0 / 0 |

Final memory samples (RSS after boundary GC / main heap):

- distinct_saved_open_8: 372.6 MiB / 44.3 MiB.
- after_interactions: 366.4 MiB / 41.1 MiB.
- after_editor_disposal: 303.6 MiB / 18.1 MiB.

Startup lifecycle regression: delaying the first hand asset and closing the full app previously continued into reading project recovery (one read after close). The new fixture proves zero recovery reads with the repaired initializer; the same fixture fails on the previous initializer. Mounted checks at asynchronous boundaries prevent late initialization and subscription creation.

Final initializer rerun (CPU capture disabled):

- 22 graphics: 150.0 ms until painted.
- 366 graphics: 660.5 ms until painted.
- 1510 graphics: 1921.8 ms until painted.
- 306 graphics: 2308.6 ms until painted.
- selection_drag_frames: build p90 5.08 ms; raster p90 4.23 ms; 0 build / 0 raster budget misses.
- zoom_frames: build p90 1.14 ms; raster p90 5.82 ms; 0 build / 0 raster budget misses.
- playback_frames: build p90 2.13 ms; raster p90 4.26 ms; 0 build / 0 raster budget misses.
- After disposal: RSS 303.4 MiB, main-isolate heap 18.1 MiB.

Compatibility check: the unchanged image-editor workflow test requires ScenePainter.time to expose current playback time. It caught the initial static snapshot value after clock isolation. ScenePainter now exposes a live getter backed by the clock while retaining the same named constructor argument; the existing test passed without weakening it. The clock regression also checks live time without rebuilding widgets.

Final live-time compatibility Profile rerun (same native fixtures, CPU capture disabled):

- 22 graphics: 144.1 ms until painted.
- 366 graphics: 635.0 ms until painted.
- 1510 graphics: 1909.8 ms until painted.
- 306 graphics: 2254.8 ms until painted.
- selection_drag_frames: build p90 4.93 ms; raster p90 5.84 ms; 0 build / 0 raster budget misses.
- zoom_frames: build p90 1.31 ms; raster p90 6.18 ms; 0 build / 0 raster budget misses.
- playback_frames: build p90 2.22 ms; raster p90 4.83 ms; 0 build / 0 raster budget misses.
- After disposal: RSS 304.0 MiB, main-isolate heap 18.1 MiB.
