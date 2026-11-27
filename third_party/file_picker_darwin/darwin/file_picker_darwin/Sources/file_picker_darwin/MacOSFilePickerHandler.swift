#if os(macOS) && canImport(FlutterMacOS)
import Cocoa
import FlutterMacOS
import UniformTypeIdentifiers

enum EntitlementMode {
    case requireWrite
    case readOrWrite
}

private extension CFString {
    static let securityFilesUserSelectedReadOnly =
        "com.apple.security.files.user-selected.read-only" as CFString
    static let securityFilesUserSelectedReadWrite =
        "com.apple.security.files.user-selected.read-write" as CFString
    static let securityAppSandbox =
        "com.apple.security.app-sandbox" as CFString
}

final class MacOSFilePickerHandler: NSObject, FlutterStreamHandler {
    private let registrar: FlutterPluginRegistrar
    private var skipEntitlementsChecks: Bool = false
    private var eventSink: FlutterEventSink?
    private var savingExport = false

    init(registrar: FlutterPluginRegistrar) {
        self.registrar = registrar
        super.init()
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "any", "image", "video", "audio", "custom", "media", "pickFiles":
            handleFileSelection(call, result: result)

        case "dir", "getDirectoryPath":
            handleDirectorySelection(call, result: result)

        case "pickFileAndDirectoryPaths":
            handleFileAndDirectorySelection(call, result: result)

        case "save", "saveFile":
            handleSaveFile(call, result: result)

        case "saveExportFile":
            handleSaveExportFile(call, result: result)

        case "revealProject":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String, !path.isEmpty else {
                result(FlutterError(code: "invalid_arguments", message: "Invalid project path", details: nil))
                return
            }
            let url = ProjectFileAccess.resolve(path)
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard FileManager.default.fileExists(atPath: url.path) else {
                result(FlutterError(code: "project_missing", message: "Project file is missing or inaccessible", details: nil))
                return
            }
            NSWorkspace.shared.activateFileViewerSelecting([url])
            result(nil)

        case "rememberProject", "readProject", "updateProject":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
                result(FlutterError(code: "invalid_arguments", message: "Invalid project path", details: nil))
                return
            }
            let operation = call.method
            DispatchQueue.global(qos: .userInitiated).async {
                let url = operation == "rememberProject" ? URL(fileURLWithPath: path) : ProjectFileAccess.resolve(path)
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                do {
                    var value: String?
                    if operation == "rememberProject" {
                        try ProjectFileAccess.remember(url)
                    } else if operation == "readProject" {
                        value = try String(contentsOf: url, encoding: .utf8)
                    } else {
                        guard let expected = args["expected"] as? String,
                              let contents = args["contents"] as? String else {
                            throw NSError(domain: "MBSketch.ProjectFile", code: 2)
                        }
                        try ProjectFileAccess.update(url, expected: expected, contents: contents)
                        try? ProjectFileAccess.remember(url)
                    }
                    let response = value
                    DispatchQueue.main.async { result(response) }
                } catch {
                    let conflict = (error as NSError).domain == "MBSketch.ProjectFile" && (error as NSError).code == 1
                    DispatchQueue.main.async {
                        result(FlutterError(code: conflict ? "project_conflict" : "project_file_failed", message: conflict ? error.localizedDescription : "Could not update the project. Reopen the file or save a new copy.", details: error.localizedDescription))
                    }
                }
            }

        case "clear":
            result(nil)

        case "skipEntitlementsChecks":
            skipEntitlementsChecks = true
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    /// Runs `checkEntitlement` on a background queue (Security framework calls are
    /// synchronous and were causing a brief main-thread stall), then hops back to the
    /// main queue: either delivering the entitlement error, or calling
    /// `onEntitlementGranted` to build and present the dialog.
    private func withEntitlementCheck(
        requiredMode: EntitlementMode,
        result: @escaping FlutterResult,
        onEntitlementGranted: @escaping () -> Void
    ) {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let entitlementError = self.checkEntitlement(requiredMode: requiredMode)

            DispatchQueue.main.async {
                if let entitlementError {
                    result(entitlementError)
                    return
                }
                onEntitlementGranted()
            }
        }
    }

    private func handleFileSelection(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        withEntitlementCheck(requiredMode: .readOrWrite, result: result) { [weak self] in
            guard let self else { return }

            let dialog = NSOpenPanel()
            let args = (call.arguments as? [String: Any]) ?? [:]

            if let initialDirectory = args["initialDirectory"] as? String,
               !initialDirectory.isEmpty {
                dialog.directoryURL = URL(fileURLWithPath: initialDirectory)
            } else if let fallbackDirectory = self.defaultDirectoryURL() {
                dialog.directoryURL = fallbackDirectory
            }
            if let title = args["dialogTitle"] as? String {
                dialog.title = title
                dialog.message = title
            }
            dialog.showsHiddenFiles = false
            let allowMultiple = (args["allowMultipleSelection"] as? Bool) ?? (args["allowMultiple"] as? Bool) ?? false
            dialog.allowsMultipleSelection = allowMultiple
            dialog.canChooseDirectories = false
            dialog.canChooseFiles = true
            // Bundle-like directories (e.g. .app, .fcpbundle) should be selectable
            // as files, matching how Finder and other native apps present them.
            dialog.treatsFilePackagesAsDirectories = false
            let extensions = args["allowedExtensions"] as? [String] ?? []
            self.applyExtensions(dialog, extensions, method: call.method)

            guard let appWindow = self.getFlutterWindow() else {
                result(nil)
                return
            }

            dialog.beginSheetModal(for: appWindow) { response in
                if response != .OK {
                    result(nil)
                    return
                }

                let fileMaps = dialog.urls.compactMap { url -> [String: Any]? in
                    let path = url.path
                    let name = url.lastPathComponent
                    let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? Int64) ?? 0
                    return [
                        "path": path,
                        "name": name,
                        "size": size
                    ]
                }

                if fileMaps.isEmpty {
                    result(nil)
                } else {
                    result(fileMaps)
                }
            }
        }
    }

    private func handleFileAndDirectorySelection(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        withEntitlementCheck(requiredMode: .readOrWrite, result: result) { [weak self] in
            guard let self else { return }

            let dialog: NSOpenPanel = NSOpenPanel()
            let args = (call.arguments as? [String: Any]) ?? [:]

            if let initialDirectory = args["initialDirectory"] as? String,
               !initialDirectory.isEmpty {
                dialog.directoryURL = URL(fileURLWithPath: initialDirectory)
            } else if let fallbackDirectory = self.defaultDirectoryURL() {
                dialog.directoryURL = fallbackDirectory
            }
            if let title = args["dialogTitle"] as? String {
                dialog.title = title
                dialog.message = title
            }
            dialog.showsHiddenFiles = false
            dialog.allowsMultipleSelection = true
            dialog.canChooseDirectories = true
            dialog.canChooseFiles = true
            // Bundle-like directories (e.g. .app, .fcpbundle) should be selectable
            // as files, matching how Finder and other native apps present them.
            dialog.treatsFilePackagesAsDirectories = false
            let extensions = args["allowedExtensions"] as? [String] ?? []
            self.applyExtensions(dialog, extensions, method: call.method)

            guard let appWindow: NSWindow = self.getFlutterWindow() else {
                result(nil)
                return
            }

            dialog.beginSheetModal(for: appWindow) { response in
                if response != .OK {
                    result(nil)
                    return
                }

                let pathResult = dialog.urls

                if pathResult.isEmpty {
                    result(nil)
                } else {
                    let paths = pathResult.map { $0.path }
                    result(paths)
                }
            }
        }
    }

    private func handleDirectorySelection(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        withEntitlementCheck(requiredMode: .readOrWrite, result: result) { [weak self] in
            guard let self else { return }

            let dialog = NSOpenPanel()
            let args = (call.arguments as? [String: Any]) ?? [:]

            if let initialDirectory = args["initialDirectory"] as? String,
               !initialDirectory.isEmpty {
                dialog.directoryURL = URL(fileURLWithPath: initialDirectory)
            } else if let fallbackDirectory = self.defaultDirectoryURL() {
                dialog.directoryURL = fallbackDirectory
            }
            if let title = args["dialogTitle"] as? String {
                dialog.title = title
                if #available(macOS 10.10, *) {
                    dialog.titleVisibility = .visible
                    dialog.titlebarAppearsTransparent = false
                }
                dialog.message = title
            }
            dialog.showsHiddenFiles = false
            dialog.allowsMultipleSelection = false
            dialog.canChooseDirectories = true
            dialog.canChooseFiles = false

            guard let appWindow = self.getFlutterWindow() else {
                result(nil)
                return
            }
            dialog.beginSheetModal(for: appWindow) { response in
                if response != .OK {
                    result(nil)
                    return
                }

                if let url = dialog.url {
                    result(url.path)
                    return
                }

                result(nil)
            }
        }
    }

    /// Unlike the byte save adapter, export delivery borrows an app-owned file
    /// and completes only after the selected document is durably copied.
    private func handleSaveExportFile(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard !savingExport else {
            result(FlutterError(code: "export_delivery_busy", message: "Another export destination is active.", details: nil))
            return
        }
        guard let args = call.arguments as? [String: Any],
              let sourcePath = args["sourcePath"] as? String, !sourcePath.isEmpty,
              let name = args["fileName"] as? String, !name.isEmpty else {
            result(FlutterError(code: "invalid_export_source", message: "The temporary export file is unavailable.", details: nil))
            return
        }
        savingExport = true
        var replied = false
        var windowObserver: NSObjectProtocol?
        func finish(_ value: Any?) {
            guard !replied else { return }
            replied = true
            if let windowObserver { NotificationCenter.default.removeObserver(windowObserver) }
            self.savingExport = false
            result(value)
        }
        withEntitlementCheck(requiredMode: .requireWrite, result: finish) { [weak self] in
            guard let self else { finish(nil); return }
            let panel = NSSavePanel()
            panel.canCreateDirectories = true
            panel.isExtensionHidden = true
            panel.showsTagField = false
            panel.nameFieldStringValue = name
            self.applyDefaultExtension(panel, fileName: name)
            if let initial = args["initialDirectory"] as? String, !initial.isEmpty {
                panel.directoryURL = URL(fileURLWithPath: initial)
            } else { panel.directoryURL = self.defaultDirectoryURL() }
            guard let window = self.getFlutterWindow() else { finish(nil); return }
            var copying = false
            windowObserver = NotificationCenter.default.addObserver(
                forName: NSWindow.willCloseNotification, object: window, queue: .main
            ) { _ in
                // Once chosen, the file copy owns the selected URL until its
                // callback. Closing the window cannot delete its source early.
                if !copying { window.endSheet(panel, returnCode: .cancel) }
            }
            panel.beginSheetModal(for: window) { response in
                guard !replied else { return }
                guard response == .OK, let destination = panel.url else { finish(nil); return }
                copying = true
                let source = URL(fileURLWithPath: sourcePath)
                let access = destination.startAccessingSecurityScopedResource()
                DispatchQueue.global(qos: .utility).async {
                    let outcome: Any
                    do {
                        let saved = try ExportFileCopy.copy(source: source, destination: destination)
                        var value: [String: Any] = ["path": saved.destination.path]
                        if saved.cleanupError != nil {
                            value["cleanupError"] = "Temporary export files could not be removed."
                        }
                        outcome = value
                    } catch {
                        outcome = FlutterError(code: "export_delivery_failed", message: "The export could not be copied.", details: nil)
                    }
                    if access { destination.stopAccessingSecurityScopedResource() }
                    DispatchQueue.main.async { finish(outcome) }
                }
            }
        }
    }

    private func handleSaveFile(
        _ call: FlutterMethodCall,
        result: @escaping FlutterResult
    ) {
        withEntitlementCheck(requiredMode: .requireWrite, result: result) { [weak self] in
            guard let self else { return }

            let dialog = NSSavePanel()
            let args = (call.arguments as? [String: Any]) ?? [:]

            dialog.title = args["dialogTitle"] as? String ?? ""
            dialog.showsTagField = false
            dialog.showsHiddenFiles = false
            dialog.canCreateDirectories = true
            dialog.isExtensionHidden = true
            dialog.nameFieldStringValue = args["fileName"] as? String ?? ""

            if let initialDirectory = args["initialDirectory"] as? String,
               !initialDirectory.isEmpty {
                dialog.directoryURL = URL(fileURLWithPath: initialDirectory)
            } else if let fallbackDirectory = self.defaultDirectoryURL() {
                dialog.directoryURL = fallbackDirectory
            }

            let extensions = args["allowedExtensions"] as? [String] ?? []
            self.applyExtensions(dialog, extensions, method: call.method)
            if extensions.isEmpty {
                self.applyDefaultExtension(dialog, fileName: args["fileName"] as? String ?? "")
            }

            guard let appWindow = self.getFlutterWindow() else {
                result(nil)
                return
            }
            dialog.beginSheetModal(for: appWindow) { response in
                if response != .OK {
                    result(nil)
                    return
                }

                if let url = dialog.url {
                    result(url.path)
                    return
                }

                result(nil)
            }
        }
    }

    private func checkEntitlement(requiredMode: EntitlementMode) -> FlutterError? {
        if skipEntitlementsChecks {
            return nil
        }

        guard let task = SecTaskCreateFromSelf(nil) else {
            return FlutterError(
                code: "ENTITLEMENT_CHECK_FAILED",
                message: "Failed to verify file_picker entitlements.",
                details: nil)
        }

        let readWriteEntitlement =
            SecTaskCopyValueForEntitlement(
                task,
                .securityFilesUserSelectedReadWrite,
                nil) as? Bool
        let readOnlyEntitlement =
            SecTaskCopyValueForEntitlement(
                task,
                .securityFilesUserSelectedReadOnly,
                nil) as? Bool

        switch requiredMode {
        case .requireWrite:
            if readWriteEntitlement != true {
                return FlutterError(
                    code: "ENTITLEMENT_REQUIRED_WRITE",
                    message:
                        "The Read-Write entitlement is required for this action.",
                    details: nil)
            }

        case .readOrWrite:
            if readWriteEntitlement != true && readOnlyEntitlement != true {
                return FlutterError(
                    code: "ENTITLEMENT_NOT_FOUND",
                    message:
                        "Either the Read-Only or Read-Write entitlement is required for this action.",
                    details: nil)
            }
        }
        return nil
    }

    private func isSandboxed() -> Bool {
        guard let task = SecTaskCreateFromSelf(nil) else {
            return false
        }
        return (SecTaskCopyValueForEntitlement(task, .securityAppSandbox, nil) as? Bool) == true
    }

    private func defaultDirectoryURL() -> URL? {
        isSandboxed() ? FileManager.default.homeDirectoryForCurrentUser : nil
    }

    private func applyExtensions(_ dialog: NSSavePanel, _ extensions: [String], method: String = "") {
        if #available(macOS 11.0, *) {
            var contentTypes: [UTType] = []
            switch method {
            case "image":
                contentTypes = [.image]
            case "video":
                contentTypes = [.movie, .video]
            case "audio":
                contentTypes = [.audio]
            case "media":
                contentTypes = [.image, .movie, .video, .audio]
            case "custom":
                contentTypes = extensions.compactMap { UTType(filenameExtension: $0) }
            default:
                if !extensions.isEmpty {
                    contentTypes = extensions.compactMap { UTType(filenameExtension: $0) }
                }
            }
            if !contentTypes.isEmpty {
                dialog.allowedContentTypes = contentTypes
            }
        } else {
            var fileTypes = extensions
            if fileTypes.isEmpty {
                switch method {
                case "image":
                    fileTypes = ["bmp", "gif", "jpeg", "jpg", "png", "webp", "heic"]
                case "video":
                    fileTypes = ["avi", "flv", "mkv", "mov", "mp4", "mpeg", "webm", "wmv"]
                case "audio":
                    fileTypes = ["aac", "midi", "mp3", "ogg", "wav", "m4a", "flac"]
                case "media":
                    fileTypes = ["bmp", "gif", "jpeg", "jpg", "png", "webp", "avi", "flv", "mkv", "mov", "mp4", "mpeg", "webm", "wmv"]
                default:
                    break
                }
            }
            if !fileTypes.isEmpty {
                dialog.allowedFileTypes = fileTypes
            }
        }
    }

    /// `saveFile()` never forwards `allowedExtensions` down to the native save
    /// dialog, so `applyExtensions` has nothing to enforce and `NSSavePanel`
    /// won't append or require any extension. Fall back to the extension of
    /// the suggested file name, so a name like "Report.txt" still enforces
    /// ".txt" even though no explicit extension list reached this call.
    private func applyDefaultExtension(_ dialog: NSSavePanel, fileName: String) {
        let ext = (fileName as NSString).pathExtension
        guard !ext.isEmpty else { return }

        if #available(macOS 11.0, *) {
            if let type = UTType(filenameExtension: ext) {
                dialog.allowedContentTypes = [type]
            }
        } else {
            dialog.allowedFileTypes = [ext]
        }
    }

    private func getFlutterWindow() -> NSWindow? {
        registrar.view?.window
    }
}
#endif
