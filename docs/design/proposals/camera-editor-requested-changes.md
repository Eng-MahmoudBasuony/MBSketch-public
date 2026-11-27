# Camera editor — requested changes

Status: implemented release candidate; final validation and publication are pending.

- Use one section named Camera, with two creation modes: Focus on elements and Free movement. Both modes reuse the established camera planning, rendering and persistence paths.
- Support focus on one element, a group or multiple selected elements, preserving group membership and member order.
- Replace the obstructive two-preview dialog with an editor-only canvas frame and a compact side panel. Choose Start or End to edit one frame at a time.
- Add camera movement from the camera timeline track at the current playhead, with explicit scene-relative timing.
- Offer Use current view, start time, duration, movement easing and in-canvas preview. Focus mode additionally exposes hold and optional return to the previous view.
- Select an existing timeline camera clip to open the same editor. Provide edit, duplicate, disable and delete actions; Delete applies only to the selected camera clip.
- Add timeline dragging and duration handles in a later stage, after characterizing overlap and existing focus behavior.
- Keep draft edits separate from committed document state. Save once as one Undo/Redo entry; cancel changes nothing. Validate stale drafts before committing.
- Preserve saved camera/focus data, user assets, manual settings, unrelated timing, Arabic/English localization, themes and preview/export parity.
- Reuse actual shared controls and services; avoid duplicated editors, business rules or speculative abstractions.

Acceptance requires regression coverage, practical editing/preview/deletion/Undo/save-reopen checks, and existing project compatibility. The visual concept remains a reference. Automated checks do not establish exact visual parity.

## Implementation boundaries

- `CameraDraftCubit` owns temporary framing and timing. Existing document history receives one validated scene replacement; cancelled and unchanged drafts create no history.
- Focus and free movement share `CameraPanel` and `CameraCanvas`, including nested scene-settings editing. Only one camera view is active during modal editing, avoiding a second animated camera canvas behind the dialog. The established focus compiler and renderer remain authoritative.
- Focus controls reuse established `FocusLimits`; free camera fields retain valid legacy timing and framing without new upper ceilings.
- Timeline clip actions use pure camera operations, preserve related focus roles and metadata, and validate conflicts before enabling or duplicating.
- Scene filmstrip samples use the shared scene renderer without the hand. Raster thumbnails are generated serially off the paint path, deduplicated, and bounded to 96 images / 16 MiB. Late jobs are discarded after cache disposal.
- Narration and pencil waveforms use semantic theme colors; document artwork colors and the personal video watermark are unchanged.
- Playback scopes, range/repeat controls, layer dragging, geometry controls and existing command paths are retained.

## Validation in progress

Focused camera, retained focus/range/selection, audio-settings and numeric-control regressions passed during implementation. Initial native profiling exposed expensive vector replay in filmstrip painting; raster caching replaces that path and is being measured against the same fixture. Full release validation, final practical RTL checks and save/reopen verification remain required before publication.
