import FlutterMacOS
import Foundation
import CoreVideo
import CoreMedia
import Cocoa
import UniformTypeIdentifiers
import CryptoKit
import Darwin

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

/// Raster-thread access is limited to this retained native buffer. Platform
/// controls and event delivery remain on the main queue.
private final class VideoFrameTexture: NSObject, FlutterTexture {
    private let lock = NSLock()
    private var pixels: CVPixelBuffer?
    func replace(_ value: CVPixelBuffer?) {
        lock.lock()
        pixels = value
        lock.unlock()
    }
    func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
        lock.lock()
        defer { lock.unlock() }
        return pixels.map { Unmanaged.passRetained($0) }
    }
}

/// One independent video workspace owns this plugin session. Registration is
/// cheap; a player/texture is created only on prepare and disposed on route exit.
final class VideoPlaybackPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
    private let registry: FlutterTextureRegistry
    private let channel: FlutterMethodChannel
    private let events: FlutterEventChannel
    private var eventSink: FlutterEventSink?
    private var preparationTask: Task<Void, Never>?
    private var clock: VideoFrameClock?
    private var texture: VideoFrameTexture?
    private var textureId: Int64?
    private var owner: String?
    private var generation = 0
    private var frameSerial = 0
    private var lastTexturePTS: Int64?

    private init(registrar: FlutterPluginRegistrar) {
        registry = registrar.textures
        channel = FlutterMethodChannel(name: "mbsketch/video-playback", binaryMessenger: registrar.messenger)
        events = FlutterEventChannel(name: "mbsketch/video-playback-frames", binaryMessenger: registrar.messenger)
        super.init()
        events.setStreamHandler(self)
    }
    static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = VideoPlaybackPlugin(registrar: registrar)
        registrar.addMethodCallDelegate(plugin, channel: plugin.channel)
        registrar.addApplicationDelegate(plugin)
    }
    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        dispatchPrecondition(condition: .onQueue(.main))
        let args = call.arguments as? [String: Any]
        do {
            switch call.method {
            case "prepare":
                guard let path = args?["path"] as? String, !path.isEmpty,
                      let origin = integer(args?["originUs"]),
                      let owner = args?["owner"] as? String, !owner.isEmpty else { throw VideoFrameClock.Failure.invalidInput }
                disposeSession()
                generation += 1
                let token = generation
                self.owner = owner
                let audioPath = args?["preparedAudioPath"] as? String
                if args?["preparedAudioPath"] != nil && (audioPath == nil || audioPath!.isEmpty) {
                    throw VideoFrameClock.Failure.invalidInput
                }
                preparationTask = Task { @MainActor [weak self] in
                    guard let self = self else { return }
                    do {
                        let url = URL(fileURLWithPath: path)
                        let clock: VideoFrameClock
                        if let audioPath = audioPath {
                            let asset = try await VideoAudioComposition.prepare(videoURL: url,
                                audioURL: URL(fileURLWithPath: audioPath), originUs: origin)
                            try Task.checkCancellation()
                            clock = VideoFrameClock(asset: asset, originUs: origin)
                        } else {
                            clock = VideoFrameClock(url: url, originUs: origin)
                        }
                        guard token == self.generation else {
                            clock.close()
                            result(FlutterError(code: "cancelled", message: nil, details: nil)); return
                        }
                        self.clock = clock
                        clock.prepare { [weak self] prepared in
                            guard let self = self, token == self.generation else {
                                result(FlutterError(code: "cancelled", message: nil, details: nil)); return
                            }
                            switch prepared {
                            case .failure(let error): self.disposeSession(); result(self.error(error))
                            case .success:
                                let texture = VideoFrameTexture()
                                self.texture = texture
                                let id = self.registry.register(texture)
                                guard id != 0 else {
                                    self.disposeSession(); result(FlutterError(code: "texture", message: nil, details: nil)); return
                                }
                                self.textureId = id
                                result(["textureId": id, "session": token])
                            }
                        }
                    } catch {
                        if token == self.generation { self.disposeSession() }
                        result(self.error(error))
                    }
                }
            case "seek":
                guard let clock = clock, validSession(args),
                      let value = integer(args?["value"]), let scale = integer(args?["timescale"]),
                      scale > 0, scale <= Int32.max else { throw VideoFrameClock.Failure.invalidInput }
                let token = generation
                clock.seek(sourceTime: CMTime(value: value, timescale: Int32(scale))) { [weak self] response in
                    guard let self = self, token == self.generation else {
                        result(FlutterError(code: "cancelled", message: nil, details: nil)); return
                    }
                    switch response {
                    case .success(let frame): result(self.publish(frame))
                    case .failure(let error): result(self.error(error))
                    }
                }
            case "play":
                guard let clock = clock, validSession(args) else { throw VideoFrameClock.Failure.notReady }
                let token = generation
                try clock.play(onFrame: { [weak self] frame in
                    guard let self = self, token == self.generation else { return }
                    self.eventSink?(self.publish(frame))
                }, onEnded: { [weak self] in
                    guard let self = self, token == self.generation else { return }
                    self.eventSink?(["kind": "ended", "session": token])
                })
                result(nil)
            case "pause":
                guard let clock = clock, validSession(args) else { throw VideoFrameClock.Failure.invalidInput }
                result(publish(try clock.pauseSnapshot()))
            case "volume":
                guard let volume = args?["volume"] as? NSNumber, validSession(args) else { throw VideoFrameClock.Failure.invalidInput }
                try clock?.setVolume(volume.floatValue); result(nil)
            case "dispose":
                guard let owner = args?["owner"] as? String, owner == self.owner,
                      args?["session"] == nil || integer(args?["session"]) == Int64(generation) else {
                    result(FlutterError(code: "stale-session", message: nil, details: nil)); return
                }
                disposeSession(); result(nil)
            default: result(FlutterMethodNotImplemented)
            }
        } catch { result(self.error(error)) }
    }
    private func integer(_ value: Any?) -> Int64? {
        guard let number = value as? NSNumber,
              CFGetTypeID(number) != CFBooleanGetTypeID(),
              number.doubleValue.isFinite,
              number.doubleValue.rounded() == number.doubleValue,
              number.doubleValue >= Double(Int64.min), number.doubleValue < pow(2, 63) else { return nil }
        return number.int64Value
    }
    private func validSession(_ args: [String: Any]?) -> Bool {
        args?["owner"] as? String == owner && integer(args?["session"]) == Int64(generation) && clock != nil
    }
    private func error(_ error: Error) -> FlutterError {
        FlutterError(code: "video-playback", message: String(describing: error), details: nil)
    }
    private func publish(_ frame: VideoFrameClock.Frame) -> [String: Any] {
        if lastTexturePTS != frame.presentationUs {
            texture?.replace(frame.pixels)
            if let id = textureId { registry.textureFrameAvailable(id) }
            lastTexturePTS = frame.presentationUs
        }
        frameSerial += 1
        return ["kind": "frame", "session": generation, "serial": frameSerial,
            "presentationUs": frame.presentationUs, "clockUs": frame.clockUs,
            "width": CVPixelBufferGetWidth(frame.pixels), "height": CVPixelBufferGetHeight(frame.pixels)]
    }
    private func disposeSession() {
        preparationTask?.cancel()
        preparationTask = nil
        generation += 1
        owner = nil
        clock?.close()
        clock = nil
        if let id = textureId { registry.unregisterTexture(id) }
        textureId = nil
        texture?.replace(nil)
        texture = nil
        frameSerial = 0
        lastTexturePTS = nil
    }
    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        eventSink = events; return nil
    }
    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        eventSink = nil
        clock?.pause()
        return nil
    }
    func applicationWillTerminate(_ notification: Notification) { disposeSession() }
}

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
