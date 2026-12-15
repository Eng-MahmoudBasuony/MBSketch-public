import Cocoa

/// The plugin borrows its registrar's view to resolve the owning Flutter window.
/// Global key/main windows may refer to another editor or an existing file panel.
func presentVideoFilePanel(_ panel: NSSavePanel, hostWindow: NSWindow?,
    completion: @escaping (NSApplication.ModalResponse) -> Void) {
    if let window = hostWindow {
        panel.beginSheetModal(for: window, completionHandler: completion)
    } else {
        panel.begin(completionHandler: completion)
    }
}
