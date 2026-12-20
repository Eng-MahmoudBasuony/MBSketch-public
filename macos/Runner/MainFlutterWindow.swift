import Cocoa
import FlutterMacOS
import AVFoundation

class MainFlutterWindow: NSWindow {
  private var startupPencil: StartupPencilAudio?
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = NSRect(x: self.frame.origin.x, y: self.frame.origin.y, width: 1360, height: 850)
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    VideoPlaybackPlugin.register(with: flutterViewController.registrar(forPlugin: "VideoPlaybackPlugin"))
    VideoMediaAccessPlugin.register(with: flutterViewController.registrar(forPlugin: "VideoMediaAccessPlugin"))
    VideoDocumentAccessPlugin.register(with: flutterViewController.registrar(forPlugin: "VideoDocumentAccessPlugin"))
    VideoExportFilesPlugin.register(with: flutterViewController.registrar(forPlugin: "VideoExportFilesPlugin"))
    HandLandmarksPlugin.register(with: flutterViewController.registrar(forPlugin: "HandLandmarksPlugin"))
    ReferenceWritingPlugin.register(with: flutterViewController.registrar(forPlugin: "ReferenceWritingPlugin"))
    startupPencil = StartupPencilAudio(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
    DispatchQueue.main.async { MBSketchDockIcon.apply() }
  }
}


/// Owns only opening pencil audio. A native queue silences it independently of
/// Dart frame delivery; no project player or document resource is borrowed.
private final class StartupPencilAudio {
  private let queue = DispatchQueue(label: "mbsketch.startup-pencil")
  private let channel: FlutterMethodChannel
  private var player: AVAudioPlayer?
  private var watchdog: DispatchSourceTimer?
  private var staleStops = 0
  private var lastMotion = ProcessInfo.processInfo.systemUptime
  private static let staleInterval = 0.18

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "mbsketch/startup-pencil", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else { result(nil); return }
      self.queue.async {
        do {
          switch call.method {
          case "prepare":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
              throw NSError(domain: "StartupPencil", code: 1)
            }
            self.stop()
            let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            player.numberOfLoops = -1
            player.volume = 0
            player.prepareToPlay()
            self.player = player
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            timer.schedule(deadline: .now(), repeating: .milliseconds(30))
            timer.setEventHandler { [weak self] in
              guard let self = self else { return }
              if ProcessInfo.processInfo.systemUptime - self.lastMotion > Self.staleInterval {
                if self.player?.isPlaying == true { self.staleStops += 1 }
                self.player?.volume = 0
                self.player?.pause()
              }
            }
            self.watchdog = timer
            timer.resume()
          case "motion":
            let args = call.arguments as? [String: Any]
            let volume = (args?["volume"] as? NSNumber)?.floatValue ?? 0
            self.lastMotion = ProcessInfo.processInfo.systemUptime
            if volume > 0 {
              self.player?.setVolume(min(1, max(0, volume)), fadeDuration: 0.035)
              if self.player?.isPlaying == false { self.player?.play() }
            } else {
              self.player?.volume = 0
              self.player?.pause()
            }
          case "status":
            let status: [String: Any] = ["playing": self.player?.isPlaying ?? false,
              "volume": self.player?.volume ?? 0, "staleStops": self.staleStops]
            DispatchQueue.main.async { result(status) }
            return
          case "stop", "fadeStop":
            self.stop()
          default:
            DispatchQueue.main.async { result(FlutterMethodNotImplemented) }
            return
          }
          DispatchQueue.main.async { result(nil) }
        } catch {
          self.stop()
          DispatchQueue.main.async {
            result(FlutterError(code: "startup-pencil", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }

  private func stop() {
    watchdog?.cancel()
    watchdog = nil
    player?.stop()
    player = nil
  }

  deinit {
    // The final reference can be released by an in-flight native queue call.
    // Messenger registration belongs to the platform thread, even on teardown.
    let closingChannel = channel
    DispatchQueue.main.async { closingChannel.setMethodCallHandler(nil) }
    watchdog?.cancel()
    player?.stop()
  }
}
