import FlutterMacOS
import Foundation
import Cocoa
import UniformTypeIdentifiers
import CryptoKit
import Darwin

/// Document grants have a separate lifetime from video readers. Coordinated
/// Foundation replacement works with a selected-file scope, without requesting
/// write access to the video's directory or placing sidecars beside user media.
final class VideoDocumentAccessPlugin: NSObject, FlutterPlugin {
    private final class Owner {
        struct Grant { let url: URL; let scoped: Bool; var packageRoot: URL? = nil }
        var grants = [String: Grant]()
        var operations = 0
        var disposing = false
        var disposalResults = [FlutterResult]()
    }
    private var owners = [String: Owner]()
    private var panel: NSSavePanel?
    private var panelOwner: String?
    private let ioQueue = DispatchQueue(label: "mbsketch.video-document-files", qos: .userInitiated)

    private weak var hostView: NSView?
    static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = VideoDocumentAccessPlugin()
        plugin.hostView = registrar.view
        let channel = FlutterMethodChannel(name: "mbsketch/video-document-access", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.addApplicationDelegate(plugin)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let id = args["owner"] as? String, !id.isEmpty else {
            fail(result); return
        }
        if call.method == "cancelPanel" {
            if panelOwner == id { panel?.cancel(nil) }
            result(nil); return
        }
        let owner = owners[id] ?? Owner()
        owners[id] = owner
        if call.method == "disposeOwner" {
            owner.disposing = true
            owner.disposalResults.append(result)
            if panelOwner == id { panel?.cancel(nil) }
            finishDisposal(id, owner)
            return
        }
        guard !owner.disposing else { fail(result); return }
        switch call.method {
        case "open", "destination", "packageDirectory":
            guard panel == nil else { fail(result); return }
            let picker: NSSavePanel
            if call.method == "open" || call.method == "packageDirectory" {
                let open = NSOpenPanel()
                open.canChooseDirectories = true
                open.canChooseFiles = call.method == "open"
                open.treatsFilePackagesAsDirectories = false
                open.allowsMultipleSelection = false
                picker = open
            } else {
                guard let name = args["name"] as? String, !name.isEmpty else { fail(result); return }
                picker = NSSavePanel()
            }
            if call.method != "packageDirectory", let type = UTType(filenameExtension: "mbsketch-video") {
                let package = UTType(exportedAs: "com.mbsketch.video-package", conformingTo: .package)
                picker.allowedContentTypes = call.method == "open" ? [type, package] : [type]
            }
            picker.allowsOtherFileTypes = false
            if call.method == "destination", let name = args["name"] as? String {
                // Configure the type first. Save panels retain their last
                // extension; supplying it twice can duplicate the suffix.
                picker.nameFieldStringValue = name.lowercased().hasSuffix(".mbsketch-video")
                    ? (name as NSString).deletingPathExtension : name
            }
            panel = picker; panelOwner = id
            presentVideoFilePanel(picker, hostWindow: hostView?.window) { [weak self] response in
                guard let self = self else { result(nil); return }
                self.panel = nil; self.panelOwner = nil
                guard !owner.disposing, response == .OK, let url = picker.url, url.isFileURL else {
                    result(nil); self.finishDisposal(id, owner); return
                }
                let token = UUID().uuidString
                owner.grants[token] = Owner.Grant(url: url, scoped: url.startAccessingSecurityScopedResource())
                var directory: ObjCBool = false
                FileManager.default.fileExists(atPath: url.path, isDirectory: &directory)
                result(["path": url.path, "token": token, "directory": directory.boolValue])
            }
        case "childGrant":
            guard let token = args["token"] as? String, let root = owner.grants[token],
                  let reference = args["relativePath"] as? String, !reference.isEmpty,
                  !reference.hasPrefix("/"), !reference.split(separator: "/").contains("..") else {
                fail(result); return
            }
            let directory = root.url.resolvingSymlinksInPath().standardizedFileURL
            let child = directory.appendingPathComponent(reference).resolvingSymlinksInPath().standardizedFileURL
            guard child.path.hasPrefix(directory.path + "/") else { fail(result); return }
            let childToken = UUID().uuidString
            // Parent grant remains live. Aliases borrow it; they do not start or
            // stop a second security scope on an unselected child URL.
            owner.grants[childToken] = Owner.Grant(url: child, scoped: false, packageRoot: directory)
            result(["path": child.path, "token": childToken])
        case "packageSourceBookmark":
            guard let token = args["token"] as? String, let grant = owner.grants[token],
                  let root = grant.packageRoot, let path = args["path"] as? String else {
                fail(result); return
            }
            let source = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL
            guard source.path.hasPrefix(root.path + "/") else { fail(result); return }
            do {
                let bookmark = try source.bookmarkData(options: .withSecurityScope,
                    includingResourceValuesForKeys: nil, relativeTo: nil)
                result(bookmark.base64EncodedString())
            } catch { fail(result) }
        case "publishPackage":
            guard let token = args["token"] as? String, let grant = owner.grants[token],
                  let from = args["staging"] as? String, let to = args["destination"] as? String else {
                fail(result); return
            }
            let root = grant.url.resolvingSymlinksInPath().standardizedFileURL
            let staging = URL(fileURLWithPath: from).resolvingSymlinksInPath().standardizedFileURL
            let destination = URL(fileURLWithPath: to).standardizedFileURL
            guard staging.deletingLastPathComponent() == root,
                  destination.deletingLastPathComponent().resolvingSymlinksInPath() == root else {
                fail(result); return
            }
            owner.operations += 1
            ioQueue.async { [weak self] in
                // RENAME_EXCL is the filesystem commit boundary: a destination
                // appearing after Dart's validation cannot be overwritten.
                let status = renamex_np(staging.path, destination.path, UInt32(RENAME_EXCL))
                let error = status == 0 ? nil : NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
                DispatchQueue.main.async {
                    if let error = error {
                        result(FlutterError(code: "package-publication", message: error.localizedDescription, details: nil))
                    } else { result(nil) }
                    owner.operations -= 1
                    self?.finishDisposal(id, owner)
                }
            }
        case "read", "write":
            guard let token = args["token"] as? String, let grant = owner.grants[token] else {
                fail(result); return
            }
            let write = call.method == "write"
            let bytes = (args["bytes"] as? FlutterStandardTypedData)?.data
            if write && bytes == nil { fail(result); return }
            let expected = args["expectedFingerprint"] as? String
            owner.operations += 1
            ioQueue.async { [weak self] in
                var value: Any?
                var failure: Error?
                var coordinationError: NSError?
                let coordinator = NSFileCoordinator(filePresenter: nil)
                if write {
                    coordinator.coordinate(writingItemAt: grant.url, options: .forReplacing, error: &coordinationError) { url in
                        do {
                            if FileManager.default.fileExists(atPath: url.path) {
                                let current = try Data(contentsOf: url)
                                guard expected == Self.digest(current) else { throw VideoFrameClock.Failure.invalidInput }
                            } else if expected != nil {
                                throw VideoFrameClock.Failure.invalidInput
                            }
                            try bytes!.write(to: url, options: .atomic)
                            value = Self.digest(bytes!)
                        } catch { failure = error }
                    }
                } else {
                    coordinator.coordinate(readingItemAt: grant.url, options: [], error: &coordinationError) { url in
                        do {
                            let data = try Data(contentsOf: url)
                            value = ["bytes": FlutterStandardTypedData(bytes: data), "fingerprint": Self.digest(data)]
                        } catch { failure = error }
                    }
                }
                DispatchQueue.main.async {
                    guard let self = self else { result(FlutterError(code: "document-access", message: nil, details: nil)); return }
                    if let error = failure ?? coordinationError {
                        result(FlutterError(code: "document-access", message: String(describing: error), details: nil))
                    } else { result(value) }
                    owner.operations -= 1
                    self.finishDisposal(id, owner)
                }
            }
        default: result(FlutterMethodNotImplemented)
        }
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    private func fail(_ result: FlutterResult) {
        result(FlutterError(code: "document-access", message: nil, details: nil))
    }
    private func finishDisposal(_ id: String, _ owner: Owner) {
        guard owner.disposing, owner.operations == 0, panelOwner != id else { return }
        for grant in owner.grants.values where grant.scoped { grant.url.stopAccessingSecurityScopedResource() }
        owner.grants.removeAll()
        owners.removeValue(forKey: id)
        let results = owner.disposalResults
        owner.disposalResults.removeAll()
        for result in results { result(nil) }
    }
    func applicationWillTerminate(_ notification: Notification) {
        for owner in owners.values {
            for grant in owner.grants.values where grant.scoped { grant.url.stopAccessingSecurityScopedResource() }
        }
        owners.removeAll()
    }
}
