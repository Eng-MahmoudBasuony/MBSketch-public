import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    // Apply after launch completion so the running Dock tile is not replaced
    // by the engine's initial application icon during startup.
    DispatchQueue.main.async { MBSketchDockIcon.apply() }
    // Flutter's debug launcher can fail to foreground a renamed app bundle.
    // Activate our own window so startup does not depend on Launch Services.
    NSApp.activate(ignoringOtherApps: true)
    mainFlutterWindow?.makeKeyAndOrderFront(nil)
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}

/// Shared by both native startup paths so they cannot replace each other's sizing.
enum MBSketchDockIcon {
  static func apply() {
    guard let path = Bundle.main.path(forResource: "MBSketchIcon", ofType: "icns"),
          let source = NSImage(contentsOfFile: path) else { return }
    let enlarged = NSImage(size: source.size, flipped: false) { rect in
      source.draw(in: rect.insetBy(dx: -rect.width * 0.05, dy: -rect.height * 0.05))
      return true
    }
    NSApp.applicationIconImage = enlarged
    NSApp.dockTile.display()
  }
}
