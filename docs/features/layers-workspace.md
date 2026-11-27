# Layers workspace

The approved compact sidebar replaces expanded per-row controls with a stable
lazy layer list and a separate, independently scrollable inspector. Its divider
changes the space allocated to the inspector. Its default split uses at most half
of available body height, capped at 260 logical pixels, so shorter editor windows
retain usable layer destinations; a user-resized split keeps its existing bounds. The surrounding editor and actual
Hosted artwork remain unchanged.

## Interaction and compatibility

- Rows display the committed drawing sequence in reverse, with actual drawing
  position badges: the top layer draws last. Search and selected-only filtering
  do not alter that sequence; filtered lists disable dragging to avoid ambiguous
  destination indices. Existing canvas-driven reveal and drag deferral remain.
- A row selects its group; checkboxes and Command/Control toggle selection, and
  Shift selects a range. Selection, filtering and inspector navigation do not
  mutate the project, create history or rebuild the drawing plan.
- Dragging a selected row moves the entire selected block while retaining member
  order. Dragging an unselected grouped row moves its group. List ordering retains
  its existing hidden/locked-element policy; canvas-order eligibility is unchanged.
- Move selection opens a temporary draft. Choose before/after a reference, first,
  last, or the final one-based position of the block's first member. A reference
  cannot be inside the moved block. The preview shows real artwork and actual
  drawing position numbers, and explains timing/compositing consequences.
- Apply validates document epoch, scene identity, source sequence and group
  membership. Stale drafts are rejected. Cancel leaves the project untouched;
  a no-op adds no history. A successful move uses the existing drawing-order commit
  path and one Undo/Redo step. Camera and narration timing are not moved implicitly.
- The inspector reuses existing timing, geometry, pen palette, image and text
  controls. Enlarged artwork and board focus do not change the document. Element
  drawing preview uses the existing playback range and shared renderer.
- Multi-selection shows mixed values and explicit additive/replacement batch
  editing. Apply changes only its selected IDs, once. A member can be inspected
  independently without losing the selection. Invalid draft numbers disable
  Apply. Existing geometry/timing bounds and image aspect-ratio behavior remain;
  edited synchronization timing retains its manual pins.
- Duplicate, group, ungroup, alignment, deletion, visibility and locking continue
  through EditorCubit. Appearance editing retains its existing content/lock
  guards. Imported artwork is not regenerated or recolored by the inspector.

## Ownership and performance

`LayerOperations` is pure: block movement, group expansion and graphic adjustments.
The shared `DrawingOrderPolicy` validates permutations. `LayerPanelCubit` owns
only temporary navigation; `LayerMoveCubit` owns its draft and borrows the editor.
`EditorCubit` owns committed state, planning and history.

`EditorWindow` creates/closes one panel Cubit shared by docked and drawer views;
tabs, member inspection and filters survive responsive crossings. Each
`LayersWorkspace` owns/disposes its local search controller and layout. The move
route closes its draft after route disposal. Artwork previews borrow the shared
ArtworkStore, retain their Future across geometry/timing changes and invalidate
only when artwork identity changes; they never dispose shared images. The list
reuses ID/position maps while its graphic list and query remain unchanged, builds
only mounted rows, and isolates sidebar repainting. Planning and analysis are not
performed in presentation build or playback frames.

## Durable checks

`tool/regression/contracts.json` registers `layers-workspace`. Run:

```sh
python3 tool/regression/check.py --run --contract layers-workspace
flutter analyze
flutter test --no-pub --dart-define=NATIVE_EXPORT_TEST=true
flutter build macos --release
python3 tool/sync_releases.py --check
```

Tests cover group/range selection, stable block permutations, final-position
arithmetic, invalid/stale drafts, timing pins, preserved unknown fields/assets,
Undo/Redo and save/reopen, real touch/mouse dragging, original geometry/timing
contracts, canvas/list reflection and intermediate shared preview/export output.
Visual fixtures cover Arabic/English; layout checks include both themes and narrow
or short sidebars. The legacy fixed drag offset was replaced by a measured point
inside the compact destination row without changing the expected permutation.

Native validation and performance results are recorded separately in
`docs/performance/layers-workspace-0.8.142.md`. Automated pointer tests and native
profile runs do not establish every physical input/device combination. No remote
publication is authorized by these local checks.
