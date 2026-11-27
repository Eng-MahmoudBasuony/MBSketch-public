// Isolated macOS presented-frame probe. It does not exercise Flutter textures,
// playing audio, annotation composition or export and cannot accept those gates.
import AVFoundation
import CoreVideo
import Foundation

func pump(until condition: () -> Bool, timeout: TimeInterval) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() && Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.005))
    }
    return condition()
}

guard CommandLine.arguments.count == 4 else {
    fputs("Usage: probe_native_seek <video> <tracking-results.json> <output.json>\n", stderr)
    exit(2)
}
let source = URL(fileURLWithPath: CommandLine.arguments[1])
let results = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))) as! [String: Any]
let engines = results["engines"] as! [String: Any]
let flow = engines["optical_flow"] as! [String: Any]
let recording = flow["recording"] as! [String: Any]
let samples = recording["samples"] as! [[String: Any]]
let stamps = samples.map { ($0["timeUs"] as! NSNumber).int64Value }
let item = AVPlayerItem(url: source)
let output = AVPlayerItemVideoOutput(pixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
item.add(output)
let player = AVPlayer(playerItem: item)
player.isMuted = true
let ready = pump(until: { item.status != .unknown }, timeout: 10)
guard ready && item.status == .readyToPlay else {
    fputs("Native video item failed readiness.\n", stderr)
    exit(1)
}
let indices = [0, stamps.count / 2, stamps.count - 1, stamps.count / 4, 0, stamps.count * 3 / 4]
var seeks = [[String: Any]]()
for index in indices {
    let requested = CMTime(value: stamps[index], timescale: 1_000_000)
    let started = ProcessInfo.processInfo.systemUptime
    var completed = false
    var successful = false
    player.seek(to: requested, toleranceBefore: .zero, toleranceAfter: .zero) { ok in
        successful = ok
        completed = true
    }
    let finished = pump(until: { completed }, timeout: 5)
    var displayed = CMTime.invalid
    var pixels: CVPixelBuffer?
    let decoded = pump(until: {
        if pixels == nil { pixels = output.copyPixelBuffer(forItemTime: player.currentTime(), itemTimeForDisplay: &displayed) }
        return pixels != nil
    }, timeout: 2)
    let shownUs = displayed.isValid ? Int64((displayed.seconds * 1_000_000).rounded()) : -1
    seeks.append(["requestedUs": stamps[index], "displayedUs": shownUs,
                  "seekCompleted": finished && successful, "pixelDecoded": decoded,
                  "latencyMs": (ProcessInfo.processInfo.systemUptime - started) * 1000,
                  "width": pixels.map { CVPixelBufferGetWidth($0) } ?? 0,
                  "height": pixels.map { CVPixelBufferGetHeight($0) } ?? 0])
}
player.pause()
item.remove(output)
player.replaceCurrentItem(with: nil)
let report: [String: Any] = ["qualification": "Paused AVPlayer native seeks only; no Flutter texture, audio-clock or playback acceptance", "source": source.path, "seeks": seeks]
let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
try data.write(to: URL(fileURLWithPath: CommandLine.arguments[3]), options: [.atomic])
