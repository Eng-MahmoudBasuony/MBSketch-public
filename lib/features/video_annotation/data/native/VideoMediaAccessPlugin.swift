import FlutterMacOS
import Foundation
import Cocoa
import UniformTypeIdentifiers

/// Explicit security-scoped media ownership, separate from playback/analysis.
/// Grants stay live until their route releases them; restoring a bookmark renews
/// stale metadata without treating a moved file as different media content.
final class VideoMediaAccessPlugin: NSObject, FlutterPlugin {
    private struct Grant { let owner: String; let url: URL; let scoped: Bool }
    private var grants = [String: Grant]()
    private var panel: NSOpenPanel?
    private var panelOwner: String?
    private weak var hostView: NSView?
    static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = VideoMediaAccessPlugin()
        plugin.hostView = registrar.view
        let channel = FlutterMethodChannel(name: "mbsketch/video-media-access", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.addApplicationDelegate(plugin)
    }
    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let owner = args["owner"] as? String, !owner.isEmpty else {
            result(FlutterError(code: "media-access", message: nil, details: nil)); return
        }
        do {
            switch call.method {
            case "choose":
                guard panel == nil else { throw VideoFrameClock.Failure.notReady }
                let picker = NSOpenPanel()
                picker.canChooseDirectories = false
                picker.allowsMultipleSelection = false
                picker.allowedContentTypes = [.movie]
                panel = picker; panelOwner = owner
                presentVideoFilePanel(picker, hostWindow: hostView?.window) { [weak self] response in
                    guard let self = self else { result(nil); return }
                    let wasOwned = self.panelOwner == owner
                    self.panel = nil; self.panelOwner = nil
                    guard wasOwned, response == .OK, let url = picker.url else { result(nil); return }
                    do { result(try self.acquire(url, owner: owner)) }
                    catch { result(FlutterError(code: "media-access", message: String(describing: error), details: nil)) }
                }
            case "restore":
                guard let encoded = args["bookmark"] as? String,
                      let data = Data(base64Encoded: encoded) else { throw VideoFrameClock.Failure.invalidInput }
                var stale = false
                let url = try URL(resolvingBookmarkData: data, options: [.withSecurityScope, .withoutUI],
                    relativeTo: nil, bookmarkDataIsStale: &stale)
                result(try acquire(url, owner: owner))
            case "release":
                guard let token = args["token"] as? String else { throw VideoFrameClock.Failure.invalidInput }
                if let grant = grants[token], grant.owner == owner {
                    grants.removeValue(forKey: token)
                    if grant.scoped { grant.url.stopAccessingSecurityScopedResource() }
                }
                result(nil)
            case "disposeOwner":
                if panelOwner == owner { panelOwner = nil; panel?.cancel(nil) }
                for token in grants.keys.filter({ grants[$0]?.owner == owner }) {
                    if let grant = grants.removeValue(forKey: token), grant.scoped {
                        grant.url.stopAccessingSecurityScopedResource()
                    }
                }
                result(nil)
            default: result(FlutterMethodNotImplemented)
            }
        } catch { result(FlutterError(code: "media-access", message: String(describing: error), details: nil)) }
    }
    private func acquire(_ url: URL, owner: String) throws -> [String: String] {
        guard url.isFileURL else { throw VideoFrameClock.Failure.invalidInput }
        let scoped = url.startAccessingSecurityScopedResource()
        do {
            let bookmark = try url.bookmarkData(options: [.withSecurityScope, .securityScopeAllowOnlyReadAccess],
                includingResourceValuesForKeys: nil, relativeTo: nil)
            let token = UUID().uuidString
            grants[token] = Grant(owner: owner, url: url, scoped: scoped)
            return ["path": url.path, "bookmark": bookmark.base64EncodedString(), "token": token]
        } catch {
            if scoped { url.stopAccessingSecurityScopedResource() }
            throw error
        }
    }
    func applicationWillTerminate(_ notification: Notification) {
        for grant in grants.values where grant.scoped { grant.url.stopAccessingSecurityScopedResource() }
        grants.removeAll()
    }
}
