# Visual focus and range controls — 0.8.107

## Interaction and ownership

The selection toolbar groups Focus and segment playback with consistent buttons and contextual tooltips. Focus reopens the existing effect for a selected target rather than adding another effect accidentally. Its responsive workspace keeps the artwork visible beside settings on wide windows and above scrollable settings on narrow windows. An editor-only video frame shows the actual compiled camera rectangle, including output aspect ratio and transformed target bounds. Space is adjustable with a slider and numeric percentage. Timing fields show start, entry, hold, independent return duration and computed end. Motion preview uses the unsaved settings; Apply creates one history change, Cancel discards the draft, and existing effects expose enable/disable and removal. Disabled camera tracks reserve their timeline duration but do not apply motion. Enabling rejects conflicts rather than overwriting other cameras.

`FocusDraftCubit` owns immutable draft states; compiled artwork and paint order are shared from the existing scene plan. No artwork parsing, additional audio players or project-plan rebuild is needed per adjustment. An owned animation controller/clock repaints only the local canvas and clock text during motion. Controllers, focus nodes, notifier and Cubit are disposed with the dialog. The shared scene renderer supplies artwork and camera evaluation; guides are painted afterward in `FocusCanvas` and never enter export. Editor navigation stays separate. Older focus metadata defaults to 15% space, symmetric return timing and enabled motion. Ordinary camera tracks and old documents retain their existing behavior.

Selected-segment playback now starts directly from selection with existing audio/seek/ticker services. Its active range and loop status are visible in the playback strip. Optional range settings expose LTR numeric endpoints, a zoomed short-range slider, Fit range/Full timeline, collapsible retained before/after margins and loop state. Apply previews the range; Cancel restores prior playback without changing the range. Temporary settings do not affect document dirty state, timing or full export. Two-decimal endpoint display accepts only its bounded rounding tolerance; actual time stays clamped to the exact project end. This prevents rounded fractional project ends from blocking preview.

## Regression and visual checks

Focused tests cover the prior move/resize/color/edit/undo workflow plus visual spacing changes, unsaved motion, cancellation, single Apply, edit/disable/remove with undo, direct playback, range pause/resume/loop/seek, scene/selection invalidation, stale dialogs and unchanged project identity. Model tests verify legacy defaults, space/return persistence, deterministic camera boundaries, disabling/re-enabling without changing track IDs, overlap protection, captured target geometry, source immutability and shared compiled artwork/order. A plain disable/re-enable retains the saved framing and track IDs even if the target moved afterward. Narrow Arabic/English forms validate errors at 320×700 and 320×560; a fractional-end fixture reproduces the numeric rounding failure. Existing intermediate renderer comparisons and decoded ProRes alpha frames protect full export duration and guide-free output.

Rendered editor screenshots are captured locally at `artifacts/review/focus-segment-0.8.107/` for Arabic/English, light/dark and 800/1360-pixel windows. Widget-test shadows are debug artifacts; the native Profile runner additionally executes the real macOS UI, draft adjustments, motion, range controls and repeated playback. Hardware audio listening/latency and arbitrary user artwork are not covered by these synthetic checks.

## Native Profile measurement

Use `tool/profiling/README.md` with `MBSKETCH_FOCUS_PROFILE=true`. The final isolated run, including eight additional workspace open/motion/cancel cycles, is preserved at `artifacts/profiling/editor-profile-107-visual-focus.json`. The earlier successful run is retained as `editor-profile-107-visual-focus-first.json`. No widget tests ran concurrently with its frame measurements. The separate runner uses synthetic files and in-memory preferences; user projects and preferences are not modified. The dense scene uses 100 SVG graphics with 240 segments each, a raster and mixed text. Existing compiled artwork is used in the focus workspace. Memory is main-isolate heap after explicit GC plus process RSS, including harness/native/GPU pools.

| Window | Recorded frames | Build p90 ms | Raster p90 ms | Build/raster budget misses |
| --- | ---: | ---: | ---: | ---: |
| 60 live space adjustments | 56 | 1.454 | 12.560 | 0 / 2 |
| Unsaved motion preview | 176 | 0.474 | 12.595 | 0 / 2 |
| Dense segment without focus | 176 | 0.760 | 9.604 | 0 / 1 |
| Dense segment with focus | 180 | 0.795 | 10.021 | 0 / 1 |
| Four focus loop batches | 240/237/240/240 | 0.773–0.840 | 9.950–10.153 | 0 / 1 each |

The controlled dense baseline and focused fixture share artwork, duration and playback bounds; the baseline has an inert camera track. Nine initial focused loops and 48 additional loops were observed (57 total). Main heap after GC was 47.913 MiB after the first focused window, then 47.918/47.925/47.931/47.934 MiB across batches. After eight workspace open/motion/cancel cycles, heap samples were 49.595/49.618/49.619/49.620/49.622/49.623/49.624/49.625 MiB. It decreased to 47.592 MiB after eight project switches and 27.712 MiB after editor disposal. RSS after GC varied approximately 396–403 MiB in focused windows and was 345 MiB after disposal. Loop stopping in the native measurement invokes the production button callback because driver hit testing of the scrolled control is unreliable; widget workflow tests exercise pointer controls separately.

Saved cold opening until paint took 148/660/1916/2243 ms for 22/366/1510/306 graphics respectively (the last scene set has denser paths). Environment: macOS 27.0.1, 12 CPUs, 2720×1714 physical pixels, DPR 2. Startup measurements exclude process bootstrap, driver connection and file-dialog interaction.

These are bounded measurements, not a guarantee of perfect frame pacing or absence of all memory leaks. Dense raster budget misses remain. Native hardware audio latency, overnight retention, worker-isolate retained heaps and arbitrary very large individual SVGs remain unmeasured. Framing stays captured rather than following moving targets; optional dimming is outside this UI change.
