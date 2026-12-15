# Changing the editor

Start in [editor_window](../lib/features/editor/presentation/editor_window). The public widget in `editor_app.dart` accepts dependencies and configuration. `editor_window_state.dart` creates the window, coordinates startup, connects the sidebar and timeline, and disposes resources. `editor_session.dart` lists the resources shared by one window.

## Trace a command

For Save, start at `bindings/workspace_view.dart` for the keyboard or `bindings/editor_commands.dart` for the native menu. Both reach `ProjectActions.save` in `bindings/project_actions.dart`. The window handles dialogs and hands off the operation to the [project files feature](../lib/features/project_files/presentation/project_save/project_save_cubit.dart). Follow the injected save callbacks in `editor_session.dart` to find storage. Test the workflow in [project_file_menu_workflow_test.dart](../test/project_file_menu_workflow_test.dart).

| Change | Start here | Responsibility to preserve |
| --- | --- | --- |
| Shortcut | `bindings/document_shortcuts.dart` and `widgets/document_shortcut_scope.dart` | Command and Control variants share a callback. Keep text editing and drawing-order mode isolated. |
| Menu item | `widgets/editor_*_menu.dart` and `bindings/header_actions.dart` | Resolve translated labels in the view. Reuse the existing command and its enablement rule. |
| Play or seek | `bindings/playback_actions.dart` and `controllers/preview_playback_clock.dart` | The clock advances time. The playback scope selects the range. Only the time label in `widgets/editor_playback_controls.dart` listens directly to ticks. |
| Board gestures | `bindings/board_view.dart` and `controllers/board_gesture_controller.dart` | Keep pointer cancellation and the undo boundary together. Use [EditorCubit](../lib/features/editor/domain/document/editor_cubit.dart) to change the document. |
| Camera draft | `bindings/camera_actions.dart` | The draft belongs to the current scene. Check scene identity before applying delayed results. |
| Export | `controllers/editor_export_controller.dart` and `widgets/editor_export_chooser.dart` | Keep the export guard and cleanup in one owner. Preview and export share the renderer. |
| Recent projects | [RecentProjectsCubit](../lib/features/project_files/presentation/recent_projects/recent_projects_cubit.dart) | Resolve source and target IDs against current state when the user drops a card. |

## Choosing a home for new code

- A widget takes immutable display inputs and callbacks. Keep focus, controllers and layout with their owning view. Use the feature's own widgets directory until a second feature needs the same behavior.
- [EditorBindings](../lib/features/editor/presentation/editor_window/bindings/editor_bindings.dart) constructs the action and view objects once per window. Pass collaborators by name. Keep their dependencies acyclic. Borrow the session for lifecycle and window resources only. The window disposes those resources.
- Follow playback and selection into `bindings/timeline_view.dart`. The strip coordinates drag identity and the playhead. Its two track widgets position the lanes. The overview reuses cards for the current document, while the fitted view culls by viewport. Keep callbacks current across selection changes and stop edge scrolling on every drag exit.
- A Cubit owns state transitions. If a rule must run from multiple entry points, extract a pure policy or use case with a focused test. Keep Flutter context and labels out of those rules.
- A repository or service handles I/O. Check that the document, selection or recording still matches after asynchronous work. Dispose resources once at their owner.
- When moving lifecycle methods, run the [source layout adapter tests](../tool/architecture/test_source_layout_adapters.py). Profiling tools instrument both current and historical checkouts.

See [affected checks](quality/affected-checks.md) for the verification scope.
