import Foundation
import Vision
import ImageIO

/// Local recognition measures lettering only. It never redraws or replaces it.
enum ReferenceWritingRecognition {
    static let maximumPngBytes = 32 * 1024 * 1024
    static let maximumPixels = 16 * 1024 * 1024
    static let maximumDimension = 8192
    static let maximumLines = 64
    static let maximumWords = 64

    static func recognize(_ png: Data, request: VNRecognizeTextRequest) throws -> [[String: Any]] {
        guard png.count <= maximumPngBytes else { return [] }
        guard let source = CGImageSourceCreateWithData(png as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0 else {
            throw NSError(domain: "ReferenceWriting", code: 1)
        }
        guard width <= maximumDimension, height <= maximumDimension,
              width * height <= maximumPixels else { return [] }
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw NSError(domain: "ReferenceWriting", code: 1)
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let supported: [String]
        if #available(macOS 12.0, *) {
            supported = try request.supportedRecognitionLanguages()
        } else {
            supported = try VNRecognizeTextRequest.supportedRecognitionLanguages(for: .accurate, revision: request.revision)
        }
        // Older systems without Arabic recognition keep legacy animation.
        guard supported.contains("ar-SA") else { return [] }
        request.recognitionLanguages = ["ar-SA", "en-US"].filter(supported.contains)
        try VNImageRequestHandler(cgImage: image).perform([request])
        func rect(_ b: CGRect) -> [Double] {
            let left = max(0, min(1, b.minX)), top = max(0, min(1, 1 - b.maxY))
            return [left, top, max(0, min(1, b.maxX) - left), max(0, min(1, 1 - b.minY) - top)]
        }
        let observations = request.results ?? []
        guard observations.count <= maximumLines else { return [] }
        var lines: [[String: Any]] = []
        for observation in observations {
            guard let candidate = observation.topCandidates(1).first,
                  candidate.string.count <= 4096 else { continue }
            let string = candidate.string
            var words: [[String: Any]] = []
            // Keep filenames, decimal numbers and attached punctuation intact.
            // Linguistic word tokenization would split ../company_ui or 1.2.3.
            var index = string.startIndex
            while index < string.endIndex {
                if string[index].isWhitespace { index = string.index(after: index); continue }
                if words.count == maximumWords { words.removeAll(); break }
                let start = index
                while index < string.endIndex && !string[index].isWhitespace { index = string.index(after: index) }
                let range = start..<index
                if let box = try? candidate.boundingBox(for: range)?.boundingBox {
                    words.append(["text": String(string[range]), "rect": rect(box)])
                }
            }
            lines.append(["text": string, "confidence": candidate.confidence,
                          "rect": rect(observation.boundingBox), "words": words])
        }
        return lines
    }
}

#if canImport(FlutterMacOS)
import FlutterMacOS

final class ReferenceWritingPlugin: NSObject, FlutterPlugin {
    private final class PendingRequest {
        let request = VNRecognizeTextRequest()
        private let lock = NSLock()
        private var cancelled = false
        var isCancelled: Bool {
            lock.lock(); defer { lock.unlock() }; return cancelled
        }
        func cancel() {
            lock.lock(); cancelled = true; lock.unlock(); request.cancel()
        }
    }
    private let queue = DispatchQueue(label: "mbsketch.reference-writing", qos: .userInitiated)
    private var requests: [String: PendingRequest] = [:]
    private static let maximumPendingRequests = 8

    static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "mbsketch/reference-writing", binaryMessenger: registrar.messenger)
        registrar.addMethodCallDelegate(ReferenceWritingPlugin(), channel: channel)
    }

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let arguments = call.arguments as? [String: Any], let id = arguments["id"] as? String,
              !id.isEmpty, id.count <= 128 else {
            result(FlutterError(code: "reference-writing-input", message: nil, details: nil)); return
        }
        if call.method == "cancel" {
            requests[id]?.cancel()
            result(nil); return
        }
        guard call.method == "recognize" else { result(FlutterMethodNotImplemented); return }
        guard let data = arguments["png"] as? FlutterStandardTypedData,
              data.data.count <= ReferenceWritingRecognition.maximumPngBytes,
              requests.count < Self.maximumPendingRequests, requests[id] == nil else {
            result(FlutterError(code: "reference-writing-input", message: nil, details: nil)); return
        }
        let pending = PendingRequest()
        requests[id] = pending
        queue.async { [self] in
            let output: Result<[[String: Any]], Error> = autoreleasepool {
                Result {
                    guard !pending.isCancelled else { throw NSError(domain: "ReferenceWriting", code: 2) }
                    return try ReferenceWritingRecognition.recognize(data.data, request: pending.request)
                }
            }
            DispatchQueue.main.async { [self] in
                requests.removeValue(forKey: id)
                if pending.isCancelled {
                    result(FlutterError(code: "reference-writing-cancelled", message: nil, details: nil)); return
                }
                switch output {
                case .success(let lines): result(lines)
                case .failure: result(FlutterError(code: "reference-writing-recognition", message: nil, details: nil))
                }
            }
        }
    }
}
#endif
