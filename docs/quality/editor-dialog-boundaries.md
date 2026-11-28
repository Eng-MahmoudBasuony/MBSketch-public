# Editor dialog boundaries

The editor opens the camera-effect and background-music dialogs. The camera
dialog keeps the existing overlap validation and reads the active scene on
Apply when no scene override was supplied. Its start and end previews reuse
the same frame editor with the appropriate settings keys. The music flow
keeps preset and file selection, trim validation, and the existing audio
edit command.

The export progress dialog observes a borrowed session. The editor retains
the route, the export latch, and session cleanup. The dialog permits
cancellation during encoding and disables it during delivery.

The scene settings and native export regression contracts cover these paths.
The export progress widget test checks the transition from encoding to saving
and confirms that removing the widget leaves the session open. The changes
are limited to presentation and do not alter render or export algorithms.
