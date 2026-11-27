import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private(set) var exportFileDelivery: ExportFileDelivery?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "MBSketchExportFileDelivery") {
      exportFileDelivery = ExportFileDelivery(registrar: registrar)
    }
  }
}

/// The bridge owns only its named staging link/copy and document-picker delegate.
/// The Dart export session retains the original encoded file until completion.
final class ExportFileDelivery: NSObject, UIDocumentPickerDelegate,
  UIAdaptivePresentationControllerDelegate {
  private final class Request {
    let result: FlutterResult
    let folder: URL
    let staged: URL
    var preparing = true
    var cancelled = false
    weak var picker: UIDocumentPickerViewController?
    init(result: @escaping FlutterResult, folder: URL, staged: URL) {
      self.result = result
      self.folder = folder
      self.staged = staged
    }
  }

  private let registrar: FlutterPluginRegistrar
  private let channel: FlutterMethodChannel
  private var pending: Request?

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    channel = FlutterMethodChannel(name: "mbsketch/export-file", binaryMessenger: registrar.messenger())
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "export_delivery_unavailable", message: "Export delivery is unavailable.", details: nil))
        return
      }
      self.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "save" else { result(FlutterMethodNotImplemented); return }
    guard pending == nil else {
      result(FlutterError(code: "export_delivery_busy", message: "Another export destination is active.", details: nil))
      return
    }
    guard let args = call.arguments as? [String: Any],
      let path = args["sourcePath"] as? String,
      let name = args["fileName"] as? String,
      !name.isEmpty, name != ".", name != "..",
      !name.contains("/"), !name.contains("\\"), !name.contains("\0"),
      let mime = args["mimeType"] as? String, !mime.isEmpty
    else {
      result(FlutterError(code: "invalid_export_source", message: "The temporary export file is unavailable.", details: nil))
      return
    }
    let source = URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL
    let files = FileManager.default
    let allowed = [files.temporaryDirectory] + files.urls(for: .cachesDirectory, in: .userDomainMask)
    guard allowed.contains(where: {
      let root = $0.resolvingSymlinksInPath().standardizedFileURL.path
      return source.path.hasPrefix(root.hasSuffix("/") ? root : root + "/")
    }),
      (try? source.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
    else {
      result(FlutterError(code: "invalid_export_source", message: "The temporary export file is unavailable.", details: nil))
      return
    }
    guard let presenter = presenter(), presenter.presentedViewController == nil else {
      result(FlutterError(code: "export_delivery_busy", message: "Close the current dialog before exporting.", details: nil))
      return
    }
    let folder = files.temporaryDirectory.appendingPathComponent("mbsketch-export-delivery-\(UUID().uuidString)", isDirectory: true)
    let request = Request(result: result, folder: folder, staged: folder.appendingPathComponent(name))
    pending = request
    // Hard-linking preserves the requested name without copying movie bytes.
    // Providers/filesystems without hard links use a file-backed copy instead.
    DispatchQueue.global(qos: .utility).async { [weak self] in
      var preparationError: Error?
      do {
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        do { try files.linkItem(at: source, to: request.staged) }
        catch { try files.copyItem(at: source, to: request.staged) }
      } catch { preparationError = error }
      DispatchQueue.main.async {
        guard let self else {
          try? files.removeItem(at: folder)
          return
        }
        guard self.pending === request else { return }
        request.preparing = false
        if request.cancelled { self.finish(request, value: nil); return }
        if preparationError != nil {
          self.finish(request, value: FlutterError(code: "export_delivery_failed", message: "The export could not be prepared.", details: nil))
          return
        }
        guard presenter.viewIfLoaded?.window != nil, presenter.presentedViewController == nil else {
          self.finish(request, value: nil)
          return
        }
        let picker = UIDocumentPickerViewController(forExporting: [request.staged], asCopy: true)
        if let initial = args["initialDirectory"] as? String, !initial.isEmpty {
          picker.directoryURL = initial.hasPrefix("file:") ? URL(string: initial) : URL(fileURLWithPath: initial, isDirectory: true)
        }
        picker.delegate = self
        picker.presentationController?.delegate = self
        request.picker = picker
        presenter.present(picker, animated: true)
        picker.presentationController?.delegate = self
      }
    }
  }

  private func presenter() -> UIViewController? {
    guard let root = registrar.viewController, root.viewIfLoaded?.window != nil else { return nil }
    // A Flutter export-progress dialog is inside this controller, not a native
    // modal. Do not present over an unrelated native file picker/alert.
    return root
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let request = pending, request.picker === controller else { return }
    // For exporting-as-copy, this callback follows the provider's completed copy.
    finish(request, value: urls.first?.absoluteString)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    guard let request = pending, request.picker === controller else { return }
    controller.dismiss(animated: true) { [weak self] in self?.finish(request, value: nil) }
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    guard let request = pending, request.picker === presentationController.presentedViewController else { return }
    finish(request, value: nil)
  }

  func sceneDidDisconnect(_ scene: UIScene) {
    guard let request = pending else { return }
    request.cancelled = true
    if request.preparing { return } // Keep its source alive until file work ends.
    if let picker = request.picker {
      picker.dismiss(animated: false) { [weak self] in self?.finish(request, value: nil) }
    } else { finish(request, value: nil) }
  }

  private func finish(_ request: Request, value: Any?) {
    guard pending === request else { return } // Exactly one method-channel reply.
    pending = nil
    // Staging cleanup is best effort and must not turn a committed save into
    // failure. The source artifact has a separate owner and is never deleted here.
    try? FileManager.default.removeItem(at: request.folder)
    request.result(value)
  }
}
