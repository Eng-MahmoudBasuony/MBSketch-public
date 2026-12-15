import FlutterMacOS
import Foundation
import CoreVideo
import CoreMedia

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
