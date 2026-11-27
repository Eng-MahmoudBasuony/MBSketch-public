# Selected-layer navigation: native Release observations

Candidate `0d767057cc51498ad239f68bfadfed1c798abf24`; macOS isolated Release `LayerRevealQA.app`, bundle `com.mbsketch.focusselectionqa.rbc860a61b7cc`. Prepared bundle at `/Users/example/.codex/qa/layer-reveal-20261005-finalization2`; ready record confirmed the candidate and contained support path. Fixture: 300 deterministic SVG layers in two scenes, SHA-256 `c6f80c8f6688c5c847d7f6367e018702e74c09fb7065f18fe3bf48eb0a458bc0`.

The actual application opened the generated recent project. Original application, projects, preferences and assets were preserved. Only QA preferences and disposable artwork positions/order were changed. QA was closed through its own discard-changes dialog afterward.

## Observed interactions

- English dark, wide window: clicking first, middle and last artwork reached the corresponding name/thumbnail and timing inputs. Clicking the orange member of the red/orange group reached that clicked member, retaining both selection highlights.
- Canvas Right arrow still moved both selected members; focus was not transferred to a property input. Undo through the toolbar remained available. Gesture and single-step history assertions are covered more precisely in the real-consumer automated tests.
- Manual scrolling away stayed at its new list position. Rapid first/last changes finished at the latest selected target.
- Narrow window: canvas selection kept tools closed; opening tools reached the retained target. The explicit Show in layers context action opened the drawer and reached that target.
- Arabic, light and dark: selected header/thumbnail and timing inputs remained visible. Empty-canvas deselection cleared selection without an automatic arrival.
- Actual layer-handle drag changed list order; toolbar Undo and a subsequent canvas selection continued working. Automated proxy tests additionally cover no-op/cancelled drop and deferral through proxy removal.

Native screenshots are retained inline in the computer-use conversation; this document does not claim a separate PNG capture exists. Durable matched headless PNG comparisons are recorded independently in `evidence/selected-layer-reveal/frozen-image-comparison.json`.

## Conditions and limitations

Initial wide capture: logical 1360×850 window at DPR 1; subsequent display observation was DPR 2. Fresh screenshots were used after rebinding. One resize attempt used obsolete coordinates and moved disposable QA artwork; it is excluded as a resize result. A later actual border drag, derived from the fresh 2720-pixel-wide screenshot, produced an approximately 560-logical-pixel-wide window and demonstrated the closed/open drawer cases. Later Arabic wide checks used the window's native zoom control.

One reorder attempt only scrolled using stale geometry and is excluded; the subsequent fresh-handle drag actually reordered. These tool-control mistakes are not attributed to production. Native observation is functional evidence, not a stopwatch performance measurement.

Additive selection, scene invalidation, select-all suppression, property-edit suppression, reduced motion and proxy cancellation have real-consumer/widget regression coverage; this session does not assert an independent native check of every such branch. Other platforms, constrained hardware and extended sessions remain unverified. Performance/retention acceptance is a separate Profile gate.
