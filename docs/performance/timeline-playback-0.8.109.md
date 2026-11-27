# Timeline playback scope — 0.8.109

## Interaction and ownership

`PlaybackScopeCubit` owns immutable editor-only playback intent, target, global bounds, temporary adjustments, loop and explicit fit requests. Project, current scene and selection use the same compiled `ProjectPlan` and existing shared audio/rendering path. Selecting a scope fits its range and stops an existing session without starting another. Manual zoom, pan and workspace resize preserve playback intent. Re-selecting a scope fits again, including a selected camera/audio clip. Missing or disabled targets remain selection intent with an explicit unavailable reason; they never fall back to project playback.

Scene bounds include incoming transition and completed hold. Graphics use the existing selected-range calculation, including linked focus. Camera clips resolve their enabled camera or focus phases at the scene's global content offset. Narration uses its scene range; background music uses the project range. Temporary range endpoints can be adjusted independently. Before/after margins are available for artwork and cameras; inapplicable margin controls are omitted for audio clips. These controls never change document timing, export range or history.

One labeled primary play button uses the current time if inside the chosen range, otherwise its beginning. Every scope supports loop. Explicit mode/scene/selected-target changes invalidate old sessions; ordinary artwork selection during scene/project playback preserves that scope. Direct selected-element and scene-clip preview retain their one-click behavior. Seeking during playback and paused preview uses the full global plan, retaining cross-scene cameras, transitions and audio offsets. An idle ruler seek sets the next playback position; the editing canvas stays editable until preview starts.

View state remains in the existing `TimelineViewCubit`. Fixed labels, tracks, ruler, seek coordinates, range guides and playhead share its scale. Horizontal scene cards disclose thumbnails, names and duration where space permits. Audio labels sit above waveforms; camera details disclose global range and focus phases. Short clips retain generous hit areas while their painted duration stays accurate. Responsive controls retain the play label at 400 pixels. The playhead notifier repaints its existing boundary without rebuilding the strip. Scroll controllers, subscriptions, timers, Cubits and ticker retain explicit owner disposal. Waveform caching stays bounded to twelve sources.

Audio seeking now retains at most one running request and one replaceable latest request. Generation checks prevent superseded loads from seeking/resuming an old session; pending request futures are completed on replacement, pause and disposal. Immediate pause cancels intent, and a pause barrier waits for all delayed pause operations before a newer seek may resume. Backend loads cannot be physically cancelled by the player API, but no unbounded seek queue or new player per scrub is created.

## Regression and UI checks

Focused tests cover immutable state/nullable copyWith/equality, global bounds, start/inside/end behavior, looping, clip targets, disabled focus, temporary adjustments, stale target removal and unchanged encoded project. Full editor workflows exercise English 1360, Arabic 800 and English 400 pixel windows: scope selection without autoplay, zoom/pan, show-playhead, same-scene selection, direct previews, stop on explicit target changes, invalid selection, removal and undo. Existing selection/move/resize/color/focus/range workflows retain their content assertions while targeting the consolidated controls. Range-dialog tests cover editable endpoints with and without applicable margins.

Audio regression tests include 500 superseded scrub requests, cancellation while loading, two outstanding delayed pauses, existing narration/music trims, offsets, looping and player reuse. Six Python tests protect audit process ownership, byte-identical fixture staging, source/catalog preservation and cleanup on success and failure. Full sequential native-export-enabled Flutter validation and the macOS Release build are required before publication.

Production-widget screenshots were inspected at multiple widths in `artifacts/review/timeline-0.8.109/`. The isolated native Profile app was visually inspected with the original artwork on an unlocked desktop. The attempted native keyboard interaction could not run through the computer-use API, so no manual native input or hardware listening approval is claimed. A review run failed test teardown after computer use activated an external SemanticsHandle; the subsequent untouched audit passed both native integration tests. Native player duplicate-response diagnostics occurred during the intensive review run; no application exception or failed playback assertion resulted, but hardware audio latency/listening remains unverified.

## Native Profile measurements

The final passing audit used `python3 tool/profiling/run_audit.py --timeline --project <local-project>`. The wrapper bundled a temporary byte-identical copy of the 67,236,602-byte project, preserving its original and production application. It restored the generated runner catalog, removed the private staged/bundled fixture and retired only its new isolated process. Raw output is local at `artifacts/profiling/editor-profile-109-timeline-real.json`.

The timeline fixture contained four scenes, 53 graphics, 121 seconds, embedded narration and drawing audio. Four batches performed 80 viewport/height/scene operations each, followed by 24 explicit scope/play/pause/seek switches. Source project identity and clean state were asserted. Measurements include harness overhead and warmed waveforms; explicit GC occurs outside frame sampling.

| Phase | Frames | Build p90 ms | Raster p90 ms | Build/raster budget misses |
| --- | ---: | ---: | ---: | --- |
| Timeline batch 1 | 79 | 3.519 | 6.371 | 0 / 0 |
| Timeline batch 2 | 78 | 3.467 | 5.906 | 0 / 0 |
| Timeline batch 3 | 78 | 3.381 | 5.744 | 0 / 0 |
| Timeline batch 4 | 78 | 3.438 | 6.114 | 0 / 0 |
| Scope/playback switches | 92 | 6.449 | 6.646 | 0 / 0 |

Main-isolate live heap after GC was about 327.32 MiB before cycles, 329.29–329.30 MiB after the four batches, 329.45 MiB after playback switches and 306.88 MiB after editor disposal. RSS after GC across batches was about 933–941 MiB, 854 MiB after playback switches and 832 MiB after disposal. Memory remains substantial for this embedded project and the harness retains its fixture/import data; stable repeated samples do not prove all native/worker resources are leak-free or establish an improvement against a matched baseline.

Synthetic saved-file cold open-to-paint timings were 155/701/2004/2496 ms; eight warmed reopens were 36–47 ms. These are the existing synthetic startup protocol, not a measured cold open of the 67 MB user project. This audit does not resolve the previously reported 5.4–7 second user-project openings. The real project was imported for timeline interaction measurement, without a dedicated cold-open latency sample. No universal 60 fps, overnight memory, arbitrary huge artwork, hardware audio latency or export throughput guarantee is made.
