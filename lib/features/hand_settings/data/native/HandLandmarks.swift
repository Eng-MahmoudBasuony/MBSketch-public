import Foundation
import ImageIO
import Vision

enum HandLandmarks {
    private static let joints: [String: VNHumanHandPoseObservation.JointName] = [
        "wrist": .wrist, "indexBase": .indexMCP, "index": .indexPIP,
        "thumbBase": .thumbMP, "thumb": .thumbIP,
        "middleBase": .middlePIP, "middle": .middleTip,
        "indexDip": .indexDIP, "thumbTip": .thumbTip,
        "middleMcp": .middleMCP, "middleDip": .middleDIP
    ]

    static func detect(_ bytes: Data) throws -> [String: [Double]]? {
        guard bytes.count <= 32 * 1024 * 1024,
              let source = CGImageSourceCreateWithData(bytes as CFData, nil),
              let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = info[kCGImagePropertyPixelWidth] as? Int,
              let height = info[kCGImagePropertyPixelHeight] as? Int,
              (40...16384).contains(width), (40...16384).contains(height),
              width * height <= 33554432,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 1
        try VNImageRequestHandler(cgImage: image).perform([request])
        guard let hand = request.results?.first else { return nil }
        var result: [String: [Double]] = [:]
        for (key, joint) in joints {
            guard let point = try? hand.recognizedPoint(joint),
                  point.confidence >= 0.3 else { continue }
            result[key] = [point.x * Double(width), (1 - point.y) * Double(height)]
        }
        return result
    }
}
