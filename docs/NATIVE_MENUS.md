# macOS menu bar

The macOS menu bar is supplied by Flutter PlatformMenuBar after startup, replacing the template menu commands. Application/File/Edit/View/Window/Help expose the same editor services as the in-app controls. Labels follow the selected interface language; macOS-provided items use the system language.

Project commands are disabled without an open project, during export/rebuild, or while another route/dialog is active. Undo/redo, clipboard, selection and lock state determine editing availability. Focused text fields receive Flutter editing Actions instead of graphic mutations. Project close uses the existing save/discard/cancel flow; native Quit retains the existing AppLifecycleListener exit guard.

Menu descriptors are retained while their language and enabled states remain unchanged so playback frames do not repeatedly rebuild the native menu. Callbacks resolve the latest editor commands when invoked. Other platforms retain the in-app menus.

The native menu test covers command dispatch, disabled save, text Select All isolation, and modal blocking/restoration. Standard macOS window/services actions remain platform-provided.

Native smoke review: an isolated macOS Release app confirmed the six native menus, disabled File actions without a project, and opening What’s New through Help. It did not exercise every native command individually.
