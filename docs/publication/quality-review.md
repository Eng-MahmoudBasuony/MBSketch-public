# Quality review and regression register

This register records the concrete defects and responsibility-boundary problems
identified during source publication preparation on 2026-11-27. It describes the
current repairs and durable coverage; it is not a claim that every platform or
the final publication candidate has completed all release gates.

## Flutter interaction and state ownership

| Reviewed problem | Repair and preserved behavior | Durable regression coverage |
| --- | --- | --- |
| Selecting Custom without importing a hand image silently removed the drawing hand. | `HandGallery` disables that choice and exposes its disabled button semantics. Valid custom images, stable hand IDs, other choices and cancellation remain supported. | [Hand availability](../../test/hand_gallery_availability_test.dart), [existing gallery flows](../../test/hand_gallery_test.dart). |
| An incomplete or invalid image color remained visible while Apply saved the previous valid value. | A complete RGB/ARGB parser validates the raw field buffer, shows localized feedback and blocks Apply. Removing the optional background clears only that field's validation state. Source image bytes and document history remain intact. | [Color validation](../../test/image_color_validation_test.dart), [actual image settings and Undo/Redo](../../test/image_settings_workflow_test.dart). |
| A failed load-more callback escaped the widget, and repeated clicks could queue duplicate page requests. | `LibraryBatchCubit` owns immutable loading/error state. It catches callback failure, retains displayed rows, permits retry and rejects concurrent requests or emissions after disposal. Local batching still avoids remote reads. | [Paging failures, retry and disposal](../../test/paged_library_grid_error_test.dart), [library workflows](../../test/library_sidebar_workflow_test.dart). |
| Custom-hand Base64 decoding ran in gallery builds and repeated allocation on rebuilds. | Gallery and selection card share asynchronous byte preparation. Each owner retains bytes until its source changes; replaced/disposed previews reject late results. No process-wide image cache was introduced. | [Decode counts, exact byte identity and lifecycle](../../test/custom_hand_preview_lifecycle_test.dart), [hand card](../../test/hand_selection_card_test.dart). |
| Layer buttons forced 28/36dp interaction areas, and tooltip text did not provide a complete named toggle node. | Touch platforms and accessible navigation receive 48dp targets around unchanged visual icons. The semantic owner supplies the label, button role, toggle state and tap action. Narrow rows retain names and controls through horizontal scrolling; desktop targets remain dense. | [Actual edge taps, screen-reader actions, scope isolation and narrow RTL/LTR](../../test/layer_action_accessibility_test.dart), [layer workspace](../../test/layers/layers_workspace_test.dart). |
| Source-faithful Flutter thumbnails bypassed CSS preparation and showed a black/cropped logo; the small Dash icon did not fill its card. | Opt-in built-in previews reuse shared SVG paint normalization, fit the full vector into the card and prepare once per asset/bundle, rejecting stale loads. Original assets and existing unmarked thumbnails are retained. | [Actual colors, extent and ownership](../../test/built_in_asset_preview_test.dart). |
| Scene settings could apply to a replacement scene or apply a hold twice while closing. | `SceneSettingsCubit` owns the temporary draft; `EditorCubit` owns committed changes and Undo/Redo. Apply validates document epoch, scene identity and conflicting fields, retains current artwork/narration, and seals the draft after Apply/Cancel. The route completes before its draft is disposed. | [Scene draft contracts](../../test/scene_settings_cubit_test.dart), [actual scene dialog](../../test/scene_settings_widget_test.dart), [nested settings workflows](../../test/camera_audio_settings_workflow_test.dart). |

`LayerInteractionTheme` scopes the input-platform policy of embedded layer
controls without changing Flutter chrome or native integration elsewhere.
Full-editor visual fixtures retain their historical Flutter host and explicitly
select desktop layer targets. Standalone desktop layer fixtures use Flutter's
per-test platform variant, which restores the override before framework invariant
checks. Android/iOS and accessible targets have separate interaction coverage.
No reference image, comparator or image mask was changed to accommodate these
repairs.

The native decoder uses `compute` for byte preparation. These regressions verify
invocation count, retained bytes and lifecycle behavior; they do not establish
frame-time or browser-worker performance measurements.

## Related class and persistence repairs

| Reviewed problem | Repair and preserved behavior | Durable regression coverage |
| --- | --- | --- |
| Save completion could attach an old document's destination to a newer session or emit after close. | Session generations and save receipts qualify completion against the active document. Existing file update identity and saved content remain associated with the attempt that produced them. | [Save ownership](../../test/project_save_cubit_test.dart), [window save sessions](../../test/project_save_session_widget_test.dart). |
| Concurrent post-save metadata writes could restore an older recent snapshot after a newer save. | Each ProjectStore serializes remember/bookmark and manual-list mutations in invocation order. A failed transaction reaches its caller without blocking the next transaction; this is a per-owner queue, not a cross-process transaction. | [Recent metadata ordering](../../test/recent_metadata_ordering_test.dart). |
| Recovery writes could finish out of order, and close could lose an already eligible snapshot. | Preserve the debounce interval, serialize dispatched writes and retain only the newest waiting eligible snapshot. Closing cancels the pending debounce while allowing eligible work to finish. | [Recovery ordering](../../test/recovery_save_debounce_test.dart), [real editor recovery](../../test/recovery_lifecycle_widget_test.dart). |
| Closing an RPC client during startup could leave a late process or stop a later connection. | Connection generations qualify each await boundary; shutdown joins late-start cleanup and reconnect waits for ownership release. | [RPC lifecycle](../../test/codex_rpc_lifecycle_test.dart), [existing protocol](../../test/script_studio_rpc_test.dart). |
| Transient waveform failures stayed cached, and process-global futures outlived editor/test owners. | Evict failed futures identity-safely and give the editor one repository shared by its timeline/dialogs. Replacing an owner closes the old waveform Cubit and rejects late completion. | [Waveform retry](../../test/waveform_test.dart), [owner lifecycle](../../test/audio_waveform_owner_test.dart), [real settings flow](../../test/camera_audio_settings_workflow_test.dart). |
| Interrupted library rename could leave item/index names inconsistent. | Per-owner serialized mutations use a durable before-image journal and recover it before later reads/mutations. | [Rename recovery](../../test/library_rename_recovery_test.dart). |
| Awaiting only a dialog pop could leave export progress or scene drafts stranded after Navigator disposal. | A shared completion helper waits for either pop or route disposal, then the transition/widget removal boundary. Four owned dialogs use it; normal confirmation retains its value and completes before draft cleanup. | [Actual route disposal and normal result](../../test/dialog_completion_test.dart). |
| Repeated export intent could open competing choosers; stale close/export results could act on a replacement document. | One Future covers chooser, preparation and batch lifetime. Dialog routes have explicit completion ownership; document epoch and active-session guards qualify later work. | [Window async boundaries](../../test/window_async_operation_boundaries_test.dart). |
| Paged library mutations could leave gaps, incorrect totals or inconsistent ID-upsert behavior. | Mutations refresh an authoritative bounded query prefix. Paged and fallback repositories retain the same ID-based update semantics instead of deriving cursors from optimistic rows. | [Paged mutations](../../test/library_paging_mutation_test.dart), [storage paging](../../test/library_storage_paging_test.dart). |
| Mutable source metadata could change committed data outside history. | Graphic, camera, scene and project constructors freeze metadata. Committing project settings snapshots mutable metadata while preserving safe immutable values and existing serialization. | [Constructor immutability](../../test/constructor_metadata_immutability_test.dart), [source compatibility](../../test/source_compatibility_test.dart). |
| Export orchestration mixed UI, encoding, delivery and temporary-file ownership; native delivery materialized an entire video in Dart memory. | `ExportSessionCubit` has immutable phases and narrow injected encoder/delivery boundaries. Native output remains an owned file through delivery; legacy byte APIs remain compatibility adapters. Destination copy/replacement preserves existing files on failure. Browser download initiation is reported separately from a confirmed native save. | [Export sessions](../../test/export_session_cubit_test.dart), [artifact delivery](../../test/export_artifact_delivery_test.dart), [byte compatibility](../../test/export_artifact_bytes_delivery_test.dart), [native media parity](../../test/export_artifact_native_test.dart). |
| Cancellation or cleanup could release files before the native encoder/writer stopped, or obscure the primary failure. | Cancellation joins encoder/writer completion before cleanup, including an EOF handshake for pre-writer FIFO aborts. Artifact leases survive delivery; cleanup warnings remain distinct from the committed save or primary encoding error. | [Cleanup contracts](../../test/export_cleanup_test.dart), [real FIFO handshake](../../test/frame_pipe_cancellation_handshake_test.dart). |

These changes introduce ownership boundaries for real asynchronous workflows,
not general-purpose managers or interfaces for every method. File length alone
is not evidence of a remaining functional defect or a reason to rewrite the
editor. This scope-specific source audit found no unresolved instance of the
listed Flutter/scene defects; platform qualification remains a separate gate.

## Recorded focused validation

The combined UI lifecycle and unchanged visual-reference run completed with
**52 passing tests**:

```sh
flutter test --no-pub --dart-define=NATIVE_EXPORT_TEST=true --concurrency=1 \
  test/custom_hand_preview_lifecycle_test.dart \
  test/layer_action_accessibility_test.dart \
  test/layers/layers_workspace_test.dart \
  test/text_operation_widget_test.dart \
  test/svg_import_widget_test.dart
```

The final full sequential suite, Release build, actual sandbox save-sheet flow,
and Android/iOS document-provider lifecycle checks must be qualified separately.
Unit tests, native copy contracts and a successful build do not by themselves
prove every platform interaction. Follow the [release workflow](../RELEASING.md)
and verify evidence against the exact publication commit.
