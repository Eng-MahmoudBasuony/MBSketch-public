import Cocoa
import CryptoKit
import FlutterMacOS
import UniformTypeIdentifiers

/// Selected-file grants and coordinated streaming publication belong here, not
/// to rendering or the document owner. Every export has one independent owner.
final class VideoExportFilesPlugin: NSObject, FlutterPlugin {
    private final class Owner {
        private let lock = NSLock()
        private var stopped = false
        func cancel() { lock.lock(); stopped = true; lock.unlock() }
        func check() throws {
            lock.lock(); let cancelled = stopped; lock.unlock()
            if cancelled { throw Failure.cancelled }
        }
        var url: URL?
        var token: String?
        var scoped = false
        var expectedDigest: String?
        var operations = 0
        var disposing = false
        var disposalResults = [FlutterResult]()
    }
    private enum Failure: Error { case invalidInput, cancelled, changedDestination, changedSource, emptyOutput }
    private var owners = [String: Owner]()
    private var panel: NSSavePanel?
    private var panelOwner: String?
    private let io = DispatchQueue(label: "mbsketch.video-export-publication", qos: .userInitiated)
    // Fixed-size copy/hash buffers bound memory independently of movie length.
    private static let chunkSize = 1_048_576

    private weak var hostView: NSView?
    static func register(with registrar: FlutterPluginRegistrar) {
        let plugin = VideoExportFilesPlugin()
        plugin.hostView = registrar.view
        let channel = FlutterMethodChannel(name: "mbsketch/video-export-files", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(plugin, channel: channel)
        registrar.addApplicationDelegate(plugin)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any], let id = args["owner"] as? String,
              !id.isEmpty else { fail(result, Failure.invalidInput); return }
        let owner = owners[id] ?? Owner()
        owners[id] = owner
        if call.method == "cancel" || call.method == "disposeOwner" {
            owner.cancel()
            if panelOwner == id { panel?.cancel(nil) }
            if call.method == "disposeOwner" {
                owner.disposing = true
                owner.disposalResults.append(result)
                finishDisposal(id, owner)
            } else { result(nil) }
            return
        }
        do {
            try owner.check()
            guard !owner.disposing else { throw Failure.invalidInput }
            switch call.method {
            case "destination":
                guard panel == nil, owner.url == nil, owner.operations == 0,
                      let name = args["name"] as? String, !name.isEmpty else { throw Failure.invalidInput }
                let picker = NSSavePanel()
                picker.allowedContentTypes = [.mpeg4Movie]
                picker.allowsOtherFileTypes = false
                picker.nameFieldStringValue = name.lowercased().hasSuffix(".mp4")
                    ? (name as NSString).deletingPathExtension : name
                panel = picker; panelOwner = id
                presentVideoFilePanel(picker, hostWindow: hostView?.window) { [weak self] response in
                    guard let self = self else { result(nil); return }
                    self.panel = nil; self.panelOwner = nil
                    guard response == .OK, let url = picker.url, url.isFileURL else {
                        result(nil); self.finishDisposal(id, owner); return
                    }
                    owner.url = url
                    owner.token = UUID().uuidString
                    owner.scoped = url.startAccessingSecurityScopedResource()
                    self.perform(id, owner, result) {
                        try owner.check()
                        // Hashing an existing movie happens on the I/O queue.
                        // A later external change must not be silently replaced.
                        let expected = try Self.digestIfPresent(url, owner)
                        return ["path": url.path, "token": owner.token!, "expected": expected as Any]
                    } accept: { value in
                        if let values = value as? [String: Any] {
                            owner.expectedDigest = values["expected"] as? String
                            return ["path": url.path, "token": owner.token!]
                        }
                        return value
                    }
                }
            case "copy":
                guard let destination = owner.url, let token = args["token"] as? String,
                      token == owner.token, owner.operations == 0,
                      let path = args["sourcePath"] as? String, !path.isEmpty,
                      path != destination.path else { throw Failure.invalidInput }
                let source = URL(fileURLWithPath: path)
                let expected = owner.expectedDigest
                perform(id, owner, result) {
                    try Self.copy(source: source, destination: destination, expected: expected, owner: owner)
                }
            default: result(FlutterMethodNotImplemented)
            }
        } catch { fail(result, error) }
    }

    private func perform(_ id: String, _ owner: Owner, _ result: @escaping FlutterResult,
                         work: @escaping () throws -> Any?, accept: @escaping (Any?) -> Any? = { $0 }) {
        owner.operations += 1
        io.async { [weak self] in
            let outcome: Result<Any?, Error>
            do { outcome = .success(try work()) } catch { outcome = .failure(error) }
            DispatchQueue.main.async {
                guard let self = self else { result(FlutterError(code: "video-export-files", message: nil, details: nil)); return }
                switch outcome {
                case .success(let value): result(accept(value))
                case .failure(let error): self.fail(result, error)
                }
                owner.operations -= 1
                self.finishDisposal(id, owner)
            }
        }
    }

    private static func digestIfPresent(_ url: URL, _ owner: Owner) throws -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let reader = try FileHandle(forReadingFrom: url)
        defer { try? reader.close() }
        var hash = SHA256()
        while true {
            try owner.check()
            let data = try reader.read(upToCount: chunkSize) ?? Data()
            if data.isEmpty { break }
            hash.update(data: data)
        }
        return hash.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func copy(source: URL, destination: URL, expected: String?, owner: Owner) throws -> Any {
        try owner.check()
        let manager = FileManager.default
        let before = try manager.attributesOfItem(atPath: source.path)
        guard ((before[.size] as? NSNumber)?.int64Value ?? 0) > 0 else { throw Failure.emptyOutput }
        let replacement = try manager.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                          appropriateFor: destination, create: true)
        defer { try? manager.removeItem(at: replacement) }
        let temporary = replacement.appendingPathComponent("encoded.mp4")
        guard manager.createFile(atPath: temporary.path, contents: nil) else { throw Failure.emptyOutput }
        let reader = try FileHandle(forReadingFrom: source)
        let writer = try FileHandle(forWritingTo: temporary)
        defer { try? reader.close(); try? writer.close() }
        var hash = SHA256(), bytes: Int64 = 0
        while true {
            try owner.check()
            let data = try reader.read(upToCount: chunkSize) ?? Data()
            if data.isEmpty { break }
            try writer.write(contentsOf: data)
            hash.update(data: data)
            bytes += Int64(data.count)
        }
        try writer.synchronize()
        try writer.close()
        let after = try manager.attributesOfItem(atPath: source.path)
        guard bytes > 0, (before[.size] as? NSNumber) == (after[.size] as? NSNumber),
              (before[.modificationDate] as? Date) == (after[.modificationDate] as? Date),
              bytes == (after[.size] as? NSNumber)?.int64Value else { throw Failure.changedSource }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?, failure: Error?, committed = false
        coordinator.coordinate(writingItemAt: destination, options: .forReplacing, error: &coordinationError) { url in
            do {
                guard try digestIfPresent(url, owner) == expected else { throw Failure.changedDestination }
                try owner.check()
                if manager.fileExists(atPath: url.path) {
                    _ = try manager.replaceItemAt(url, withItemAt: temporary)
                } else {
                    try manager.moveItem(at: temporary, to: url)
                }
                committed = true
            } catch { failure = error }
        }
        if let error = failure ?? coordinationError { throw error }
        guard committed else { throw Failure.emptyOutput }
        return ["path": destination.path, "bytes": bytes,
                "sha256": hash.finalize().map { String(format: "%02x", $0) }.joined()] as [String: Any]
    }

    private func fail(_ result: FlutterResult, _ error: Error) {
        let cancelled = (error as? Failure) == .cancelled
        result(FlutterError(code: cancelled ? "export-cancelled" : "video-export-files",
                            message: String(describing: error), details: nil))
    }
    private func finishDisposal(_ id: String, _ owner: Owner) {
        guard owner.disposing, owner.operations == 0, panelOwner != id else { return }
        if owner.scoped { owner.url?.stopAccessingSecurityScopedResource() }
        owners.removeValue(forKey: id)
        for result in owner.disposalResults { result(nil) }
        owner.disposalResults.removeAll()
    }
    func applicationWillTerminate(_ notification: Notification) {
        for owner in owners.values {
            owner.cancel()
            if owner.scoped { owner.url?.stopAccessingSecurityScopedResource() }
        }
        owners.removeAll()
    }
}
