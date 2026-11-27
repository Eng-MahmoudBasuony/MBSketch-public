# Reveal the active canvas selection in layers

Baseline: `424cffc` (`0.8.115+180`). Candidate `0d76705` is implemented; accumulated checks and native functional observations passed within the limits below. Independent review accepted the bounded native functional and Profile gates; other-platform and prolonged-session limits remain explicit. No project schema, rendering, timing, export, artwork ownership or Undo/Redo policy changes.

## Ownership and behavior

`LayerRevealIntent` is editor presentation state: scene ID, actual clicked member ID, selection source and request revision. It is not saved and does not alter document history. Every actual click renews a request; document/property updates do not. The existing EditorCubit still exclusively owns group/additive selection and document edits. Its stream invalidates navigation after deletion, deselection, scene changes, load or history restoration.

`RevealableLayerList` owns its ScrollController and only mounted-row geometry. It keeps the existing lazy ReorderableListView, reversed display order, card appearance, field controllers and reorder commit path. It makes no focus requests. Canvas gestures defer navigation, while manual scrolling cancels the current request. New requests replace older work. Closed tools remain closed; opening them resolves the retained target. The localized element menu supplies explicit Show in layers.

The measured header/timing band is the editing entry. If it is already visible, scrolling does nothing. A card taller than the viewport is aligned at the beginning of that band rather than centered or forced entirely into view. Reduced motion uses immediate positioning with the same identity/layout validation.

For distant unbuilt rows, three estimates based on mounted measured extents accelerate navigation. They are not fixed-height calculations or proof of arrival. If needed, measured edge traversal follows, with a bound derived from the current item count. Parked keep-alive geometry and drag proxies are excluded. The registry removes disposed rows; no all-item height cache or second artwork cache exists. Each layout/animation validates the current scene, target, request and interaction gates. Initial animation is 220 ms, refinements 60 ms; these are animation durations, not a claimed upper bound on total distant navigation time.

Reorder deferral follows the actual overlay proxy lifetime. Flutter's onReorderEnd precedes drop completion and is absent on cancellation, so it cannot release the gate alone. A QA-covered proxy lease handles normal/no-op drop and cancellation, including cancellation before the proxy's first build, without guessed delays or focus restoration.

## Evidence and remaining verification

- New positive canvas regression fails on the unchanged baseline in English and Arabic and passes on the candidate.
- Unit scenarios include 300 periodic variable-height rows, clustered tall/short rows, a 10,000-pixel row, first/middle/last targets, source changes, rapid requests, manual cancellation and fresh clicks, deferred gestures, hidden tools, scene changes and reduced motion.
- Real EditorWindow consumers cover clicked group members, additive clicks, preserved canvas focus and arrow movement, property edits without navigation, Undo/Redo, actual canvas drag, layer reorder and the explicit context-menu action.
- Headless reference/candidate comparison: 40 exact matching images and four matching responsive traces, English/Arabic, light/dark, 560/1360 width, representative SVG/text/image/multi-selection and text scaling. This is not native platform parity.
- Frozen source: analysis, 16 focused feature tests, full 1211-test release preparation and macOS Release passed. [Durable automated evidence](evidence/selected-layer-reveal/automated-validation.json).
- [Native Release observations](selected-layer-reveal-native-qa.md) cover actual consumer navigation, grouped targets, manual scrolling, closed drawer/explicit action and Arabic/English light/dark cases. Distinct failed coordinate attempts are excluded.
- [Proportional Profile comparison](selected-layer-reveal-profile.md): two independent pairs, three cycles per process, matched 1360×818 content viewport/DPR 2/120 Hz. Reviewer accepted the bounded no-material-repeated-regression gate; no RAM or speed improvement claimed. Readiness/double-dispose QA failures are preserved separately. Unexplained bounded residual owners and untested platforms/long sessions remain explicit.

Raw attempts are retained under ignored `artifacts/review/layer-reveal`; final durable results and independent review will be added before adoption. An independently modified local AGENTS.md is excluded from this feature's commits.

## Independent adoption review

Reviewer inspected production `0d76705`, caller/request semantics, mounted geometry/proxy ownership, positive baseline failures, raw validation log fingerprints and the 40 matched PNGs. All 1211 native-enabled tests, analysis and macOS Release passed for frozen production. Reviewer then independently re-derived Profile metrics and verified frozen fixture/template/AOT and inverse QA teardown instrumentation. Accepted within the documented macOS scenario; no unconditional all-platform or zero-retention claim. Final intended-file partition, clean exact-commit packaging and verified remote publication remain delivery checks.
