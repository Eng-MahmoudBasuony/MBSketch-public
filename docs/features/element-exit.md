# Optional element exit

Existing and newly created elements stay visible by default. In the layer
inspector, open **Advanced → After drawing**. Choose **Disappear after drawing**
to reveal hold time, exit duration and fade/subtle shrink/directional slide.
The hold begins at the element's actual compiled drawing completion, not its
initial start. Zero hold or duration is supported. Switching back to Keep visible
removes only this optional extension; it does not delete the element.

The route edits a temporary draft. Preview prepares the scene once, seeks to the
selected exit and supports play/pause and scrubbing. This focused animation
preview is silent; the editor's existing selection preview includes narration.
After Apply, selection preview and scene filmstrips include the exit. Editing and
completed artwork framing continue to show the element so it remains selectable.

Selected unlocked targets receive the chosen behavior together; each target's
hold starts after its own drawing. A mixed selection is normalized to the selected
values on Apply. Locked and unrelated elements are retained. Apply is one document
Undo/Redo step; no-op creates no history. Cancel changes nothing. Intervening edits,
reloads, scene changes and edit/undo cycles invalidate the draft rather than
silently overwriting newer work.

An exit beyond the scene end is reported. The feature never extends the scene,
changes narration/camera clocks, inserts a new graphic or changes drawing order.
Increase the scene hold explicitly or shorten the element's hold to show the full
exit. Selection preview clips the element's playback end to its scene duration;
existing explicit preview margins remain supported.

## Boundaries

- `ElementExitSettings`: pure validation and namespaced optional JSON composition.
  Missing, malformed and unknown future settings remain visible during playback;
  raw unknown source data survives normal project serialization.
- `ElementExitPlan`: precompiled scheduling and an immutable motion strategy.
  Fade, shrink and slide implement the small `ExitMotionStrategy` contract.
  New motions extend this implementation boundary and shared regression tests.
- `ElementExitCubit`: owns draft inputs/prepared preview/cancellation identity,
  borrows the document and artwork store. It creates or disposes no shared assets.
- `EditorCubit`: owns the only document commit and existing Undo/planning path.
- The route owns its animation controller and closes its draft. Playback repaints
  only its preview subtree; it neither rebuilds plans nor decodes exit settings.
- `DoodleRenderer`: applies the prepared exit in the same path used by preview and
  export. Exit layers preserve underlying artwork, opacity, rotation and legacy
  rendering. Editor framing intentionally keeps artwork visible.

## Verification

Run `python3 tool/regression/check.py --run --contract element-exit`. This includes
encoded MP4 intermediate-frame parity via the native-export define, legacy image
workflows, cache reuse, backward seeks, compositing, settings persistence, stale
sessions, invalid inputs, cancellation, locked targets, Undo and Arabic/English UI.
Full-suite, Release build, real Hosted UI and matched performance remain separate
acceptance gates. See the associated local evidence; a build alone is not acceptance.

The wider card/renderer refactor is explicitly postponed until the owner has
received and accepted this feature's local runnable build and authorizes starting.
