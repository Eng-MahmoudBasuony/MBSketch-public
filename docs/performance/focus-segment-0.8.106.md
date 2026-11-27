# Focus and selected-segment preview — 0.8.106

## Architecture and behavior

`FocusEffect` validates transformed graphic bounds and compiles one logical effect into existing immutable camera moves. Framing uses the output aspect ratio with proportional padding and a capped zoom. The scene camera at the effect start supplies the entry/return reference; editor navigation does not participate. Shared time evaluation and rendering supply both preview and export. Geometry is captured on Apply, not recalculated per frame. Moving, hiding or retiming the target keeps that snapshot until reapplied; deletion removes its linked camera tracks in the same reversible document change. Scene duplication remaps linked IDs.

Focus rejects overlap with existing camera movement, including later movement when return is disabled. Adjacent camera tracks remain valid. Return restores the captured starting camera and holds it until the next camera track; without return the focused camera stays through scene end. Each Apply produces one undo entry. Metadata lives in the existing camera source JSON, preserving ordinary camera tracks and projects without focus. Other-element dimming and target following are not included.

Selection toolbar and context menu provide Focus and Preview selected segment. Focus can also be edited or removed from the timeline/scene camera list. Preview derives global bounds from actual selected graphic timing (including linked focus), adds adjustable margins, and offers a range slider and loop switch. Its range remains temporary: existing ticker, audio players, seek evaluation and renderer are reused; document/export duration and dirty state stay unchanged. Selection, scene, document revision and project changes stop a ranged session. Asynchronous start/dialog results are guarded against stale owners.

## Verification

Focused coverage includes rotated portrait/landscape framing, transition boundaries, direct seeking, captured reference return, adjacency/overlap, no-return persistence, save/reopen, target deletion/undo and scene duplication. Intermediate transparent artwork frames compare shared preview and export output. A native ProRes alpha MOV is decoded at representative frames and compared with the shared renderer using bounded codec tolerances; frame count proves full export duration. Existing drawing/move/resize/color/undo workflows run in Arabic/English, light/dark at 800/1360 pixels. New dialogs additionally validate times and conflicts at 320 pixels. Temporary range tests cover timing offsets, margins, instantaneous drawings, pause/resume/seek/loop, unchanged document state, selection invalidation and stale scene dialogs. Audio tests cover repeated trim-aware seeks with reused players and pending-load cancellation.

## Native Profile method

See `tool/profiling/README.md` and use `MBSKETCH_FOCUS_PROFILE=true`. The separate runner uses synthetic temporary projects and in-memory preferences. It measures real native Profile FrameTimings, main-isolate retained heap after explicit GC, and process RSS. GC occurs outside frame sampling. The controlled dense scene has 100 SVG graphics with 240 segments each, a raster and mixed text; comparison fixtures share artwork, playback bounds and total duration. The baseline uses an inert camera track; the focused fixture adds smooth entry/hold/return. Range preview opens through production controls. Four repeated loop batches, eight project switches and editor disposal follow.

The first report is preserved locally at `artifacts/profiling/editor-profile-106-focus.json`. A final-source confirmation is preserved at `artifacts/profiling/editor-profile-106-confirmation.json`. These reports are ignored measurement artifacts, not installed app dependencies.

### First run

| Window | Frames | Observed loops | Build p90 (ms) | Raster p90 (ms) | Raster budget misses |
| --- | ---: | ---: | ---: | ---: | ---: |
| Dense range without focus | 180 | 9 | 0.749 | 9.611 | 1 |
| Dense range with focus | 180 | 9 | 0.732 | 10.056 | 1 |
| Focus batches | 4 × 240 | 49 | 0.717–0.749 | 10.015–10.149 | 1 per batch |

No build budget misses occurred in these windows. Main-isolate heap after GC was 47.844 MiB after the first focus window, then 47.848/47.855/47.862/47.869 MiB after successive batches. It decreased to 27.644 MiB after editor disposal; external heap decreased to 256 bytes. Process RSS after GC fluctuated approximately 378–384 MiB during batches and decreased to 326 MiB after disposal. This is bounded retention evidence, not proof of no leaks.

Saved-project cold opening until paint took 150/648/1912/2181 ms for 22/366/1510/306 graphics respectively; the last fixture has denser paths. Initialization excludes process bootstrap, driver connection and file-dialog time. Hardware: macOS 27.0.1, 12 CPUs, 2720×1714 physical pixels, DPR 2.

### Final-source confirmation

The second native run passed on the final production source. Without focus, build/raster p90 were 0.738/9.666 ms; with focus they were 0.749/10.087 ms, each over 180 frames and nine loops. Four 240-frame focused batches completed another 48 loops (57 total focus loops), with build p90 0.732–0.745 ms and raster p90 9.955–10.084 ms. Each window again had zero build and one raster budget miss. The incremental raster p90 cost in this controlled sample was about 0.42 ms.

Main heap after GC progressed from 47.845 MiB after the first focus window to 47.849/47.856/47.863/47.869 MiB across batches, 47.508 MiB after eight project switches and 27.645 MiB after editor disposal. Process RSS after GC varied around 395–402 MiB during focused batches and was 344 MiB after disposal, illustrating allocator variation between runs. Saved cold opening until paint was 131/664/1900/2209 ms for the same four fixtures.

## Limits

Synthetic Profile sessions include harness overhead and are not universal Release latency guarantees. Comparison measures this feature's incremental cost, not an improvement to every workload. Raster budget misses remain visible in dense playback. RSS includes GPU/native allocator pools and GC perturbs boundary samples. Overnight retention, arbitrary large individual SVGs, linked audio hardware latency and human listening sync remain unmeasured; audio behavior is covered with controlled players. No claim of complete leak absence or perfect performance for all projects is made.
