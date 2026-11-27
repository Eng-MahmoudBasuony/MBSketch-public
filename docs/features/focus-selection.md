# Focus on selection — candidate 0.8.115+180

Reference: accepted integration `d422e8022ca369433ae5afa76f597b74742557e5`.
Independent design review: existing technical reviewer; accepted conditionally after
restoring the unrelated single-shape edit guard and rejecting stale ScenePlans.

## Behavior and boundaries

One resolver expands selected groups to visible member IDs, including locked
members. Arbitrary visible selections use the same rotated `graphicBounds` union.
Default start requires the current compiled ScenePlan and takes the latest target
completion, rather than recomputing duration heuristics. Busy/stale plans are rejected. Existing explicitly timed effects in unsaved
camera-only settings copies may share artwork only with the exact same Graphic
objects and order; no stale-plan timing fallback is allowed.
No graphic, group, drawing order, artwork, timing engine or export service changes.

Version 2 of `FlutterElementFocus` stores immutable `targetIds` and captured camera
center/zoom/raw bounds/padding. Existing version 1 targetId metadata derives its
exact destination from entry/hold or the return move's origin. Ordinary CameraMove
tracks remain playback/export truth. Legacy padding edits adjust the captured
view because old metadata has no unpadded bounds; they never consult moved targets.

Timing and enable edits preserve framing. Padding uses captured bounds. Explicit
refresh resolves the saved IDs against current visible elements and previews a new
unsaved draft. Group membership changes cannot add targets to an existing effect.
The camera format supports zoom >=0.01; an unrepresentably large union is rejected
with a translated error instead of silently clipping it at that floor.

Deleting targets intentionally no longer deletes the camera effect. Missing IDs
remain as historical references, surviving IDs resolve normally, and missing or
hidden status is shown. If none remain visible, refresh is disabled while saved
motion, timing, enable, removal and Undo/Redo remain available. This deliberately
replaces the old deletion expectation and the single-only command restriction;
all unaffected checks remain. The old missing-target refusal is replaced by a
positive real-dialog test covering disabled refresh, playback, cancel and removal.

Clipboard keeps its existing graphics-only policy: pastes obtain new IDs and do
not copy/retarget the source camera. Scene duplication remaps every present target
and preserves missing historical IDs and framing. No new resource ownership,
caches, subscriptions or high-frequency state channels were introduced.

## Evidence and acceptance gates

Local ignored evidence: `artifacts/review/focus-selection/` (preserved failed test
attempts as well as successful replacements). 37 initial existing-path checks
passed; the expanded consumer run covered both languages. Focused domain checks
cover group/hidden/locked/rotation/overlap/zoom-out/current schedule/frozen framing/
refresh/clipboard/deletion/history/duplicate/reopen/legacy tracks. Eight actual
shared-renderer preview/export RGBA samples match exactly for Arabic/English text,
arrow, white-filled frame and transparency. Single/multi MOV native encoder checks
passed. Representative focus-hold PNG inspected: text and arrow fit, lettering and
intentional white fill remain intact. This is output inspection, not native UI QA.

Required before publication: clean-candidate `prepare_release.py` (analysis, full
sequential native-enabled suite, macOS Release packaging), independent final
review, and isolated native UI QA covering group/multi/single selection, timing,
preview/seek, frozen framing, explicit refresh/cancel/apply, missing/hidden targets,
removal, Undo/Redo and save/reopen. Arabic/English, light/dark and narrow/wide layouts
must be inspected. QA readiness is a separate gate; building/hashing is insufficient.

`tool/qa/prepare_focus_selection.py` freezes source and creates a fresh bundle ID,
verified native host/entitlements, contained paths and in-memory QA preferences.
It seeds only generated projects and never launches or activates windows. Device
session estimate: 20–25 minutes after preparation, no original projects/settings
modified. Required native interaction remains **pending and blocking publication**.
Other platforms have no native GUI evidence yet. No RAM or speed improvement claimed.
QA path tests prove fresh-contained directory creation and rejection of dangling
symlink parents without creating their destinations. Failed new assertions that
expected absence of the established disabled=false toggle flag were corrected
to assert the flag policy while keeping IDs, timing, geometry and metadata exact.
Startup-latency investigation and rejected ZIP worker remain separate and unchanged.


## Native session — 2026-10-05, bounded result

Frozen production candidate: `23a04c326431ced5026f48aa484fc39e72b96a53`.
The official clean-source release validation passed1195 tests (native export
included), analysis, catalog checks and universal macOS Release packaging.
Native QA ran in a separate bundle/container using generated projects and
in-memory preferences; original projects/settings were not modified.

Evidence: `/Users/example/.codex/qa/focus-selection-20261005-attempt1/native-session-1/session-report.json`.
The permanent folder includes native screenshots, the saved QA project, actual
MOV and extracted hold/alpha frames. Native single/multi default timing, group
selection, frozen framing after movement, explicit refresh Cancel/Apply,
remove/Undo/Redo, ungroup, partial/all missing targets and disabled refresh with
no targets passed. Wide Arabic/English dialogs in both themes were inspected.
The actual saved MOV is1920×1080 ProRes with alpha,30fps,102frames,3.4seconds
(including the existing0.5second closing hold). The focus hold contains complete
Arabic/English text, arrow and white-filled frame.

**Publication remains blocked.** Native save succeeded, but reopening did not:
the CUA GoTo panel failed to complete selection; this is not a persistence pass.
Native hidden/locked selection, timing conflict/enable interactions, complete
narrow/wide crossing and retained input, and representative native seek frames
remain unverified. After resize, accessibility temporarily exposed only the
window root; coordinate control recovered after closing the dialog. These tool
failures are not assigned to production without reproduction. Screenshot names
that came from failed preparation are explicitly labelled in the JSON manifest;
`ar-dark-narrow.png` does not establish a narrow-layout pass.
No additional RAM/Profile measurement or improvement claim is made. Full-source
checks were not repeated for this documentation-only update. Candidate package
and source remain preserved; no promotion, push, tag or release was performed.


## Native completion and publication review — 2026-10-05

Session2 used the same frozen production source23a04c3 and isolated Release QA.
Native Open picker reopened the saved project using AX path input and KP_Enter;
saved target IDs, timing and framing were retained. Disable/enable Apply preserved
the other settings. Actual logical window width1512→582→1512 at DPR2 crossed the
layout breakpoint both ways: the hold draft.65 was edited to.70 narrow, retained
wide, then Cancel restored.50. Visible locked Arrow was included in a new group
focus draft; hidden English was excluded. Cancel created no effect. A separate
QA-only fixture with an enabled manual camera1.80–2.20 rejected focus enable/Apply
with the explicit overlap message; Cancel retained the disabled effect.

Paused native preview sought1.60/1.80/2.25/2.70 and back to2.25; project preview
reached2.90. Five frames were extracted from the previously saved actual MOV,
without rerendering. Preview/export composition is qualitatively consistent:
English is cropped during entry/return in both; all targets fit during hold.
This is not an exact-pixel or every-frame native comparison. Other platforms,
devices and long sessions remain unverified. No performance/RAM claim.

Evidence: `/Users/example/.codex/qa/focus-selection-20261005-attempt1/native-session-2/session-report.json`.
The manifest explicitly excludes failed edge clicks/resize attempts despite their
filenames. Independent technical reviewer inspected all29 hashes, key native
screenshots and all five extracted frames, and closed the five prior native gates
within this protocol. Source acceptance is approved; publication still requires
clean exact-commit packaging, matching tag/main/develop, and verified three release
assets. This supersedes the pending native-gate status above, while preserving the
previous attempt. Original app/projects remained open/untouched; owned QA and
caffeinate ended after completion. ZIP worker/startup diagnosis remain excluded.
