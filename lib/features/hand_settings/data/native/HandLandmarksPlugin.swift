import FlutterMacOS
import Foundation

final class HandLandmarksPlugin: NSObject, FlutterPlugin {
    private let queue = DispatchQueue(label: "mbsketch.hand-landmarks", qos: .userInitiated)

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "mbsketch/hand-landmarks", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(HandLandmarksPlugin(), channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard call.method == "detect", let input = call.arguments as? FlutterStandardTypedData else {
            result(FlutterMethodNotImplemented)
            return
        }
        let bytes = input.data
        queue.async {
            let joints = try? HandLandmarks.detect(bytes)
            DispatchQueue.main.async { result(joints) }
        }
    }
}
