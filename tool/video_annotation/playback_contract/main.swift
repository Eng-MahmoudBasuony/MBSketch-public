import Foundation
import CoreVideo
import CoreMedia

func pump(until condition: () -> Bool, timeout: TimeInterval) -> Bool {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() && Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.003))
    }
    return condition()
}
func require(_ condition: Bool, _ message: String) {
    if !condition { fputs(message + "\n", stderr); exit(1) }
}
require([4, 5].contains(CommandLine.arguments.count), "video metadata output and optional prepared audio required")
let metadata = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[2]))) as! [String: Any]
let stamps = (metadata["frameTimesUs"] as! [NSNumber]).map { $0.int64Value }
let ticks = (metadata["frameTicks"] as! [[NSNumber]]).map {
    CMTime(value: $0[0].int64Value, timescale: $0[1].int32Value)
}
let origin = (metadata["originUs"] as! NSNumber).int64Value
let videoURL = URL(fileURLWithPath: CommandLine.arguments[1])
var clock: VideoFrameClock!
if CommandLine.arguments.count == 5 {
    var compositionError: Error?
    Task { @MainActor in
        do {
            let asset = try await VideoAudioComposition.prepare(videoURL: videoURL,
                audioURL: URL(fileURLWithPath: CommandLine.arguments[4]), originUs: origin)
            clock = VideoFrameClock(asset: asset, originUs: origin)
        } catch { compositionError = error }
    }
    require(pump(until: { clock != nil || compositionError != nil }, timeout: 10)
        && clock != nil, "mixed composition preparation failed: \(String(describing: compositionError))")
} else {
    clock = VideoFrameClock(url: videoURL, originUs: origin)
}
var prepared = false
var prepareError: Error?
clock.prepare { result in
    switch result { case .success: prepared = true; case .failure(let error): prepareError = error }
}
require(pump(until: { prepared || prepareError != nil }, timeout: 10) && prepared, "readiness failed")
try clock.setVolume(0)
var seeks = [[String: Any]]()
for index in [0, stamps.count / 2, stamps.count - 1, stamps.count / 4, 0] {
    var done = false
    let start = ProcessInfo.processInfo.systemUptime
    clock.seek(sourceTime: ticks[index]) { result in
        switch result {
        case .success(let frame):
            seeks.append(["requestedUs": stamps[index], "displayedUs": frame.presentationUs,
                "width": CVPixelBufferGetWidth(frame.pixels), "height": CVPixelBufferGetHeight(frame.pixels),
                "latencyMs": (ProcessInfo.processInfo.systemUptime - start) * 1000])
        case .failure: break
        }
        done = true
    }
    require(pump(until: { done }, timeout: 4), "seek timed out")
}
require(seeks.count == 5 && seeks.allSatisfy { ($0["requestedUs"] as! Int64) == ($0["displayedUs"] as! Int64) }, "seek PTS mismatch")
// A media-clock seek inside a held image must not rewind to that image's PTS.
// Keep this separate from the exact rational frame-boundary checks above.
let heldIndex = (0..<(stamps.count - 1)).max { a, b in
    stamps[a + 1] - stamps[a] < stamps[b + 1] - stamps[b]
}!
let requestedClock = stamps[heldIndex] + (stamps[heldIndex + 1] - stamps[heldIndex]) / 2
var heldSeek: [String: Any]?
var heldSeekFinished = false
clock.seek(sourceTime: CMTime(value: requestedClock + origin, timescale: 1_000_000)) { result in
    if case .success(let frame) = result {
        heldSeek = ["requestedClockUs": requestedClock, "clockUs": frame.clockUs,
            "expectedDisplayedUs": stamps[heldIndex], "displayedUs": frame.presentationUs]
    }
    heldSeekFinished = true
}
require(pump(until: { heldSeekFinished }, timeout: 4), "held-clock seek timed out")
require(heldSeek != nil && (heldSeek!["displayedUs"] as! Int64) == stamps[heldIndex]
    && abs((heldSeek!["clockUs"] as! Int64) - requestedClock) <= 1000,
    "held-clock seek rewound or displayed another image")
var reset = false
clock.seek(sourceTime: ticks[0]) { result in
    if case .success = result { reset = true }
}
require(pump(until: { reset }, timeout: 4), "held-clock seek reset failed")
let validPTS = Set(stamps)
var frames = [[String: Any]]()
let start = ProcessInfo.processInfo.systemUptime
try clock.play { frame in
    frames.append(["displayedUs": frame.presentationUs, "clockUs": frame.clockUs,
        "elapsedMs": (ProcessInfo.processInfo.systemUptime - start) * 1000])
}
_ = pump(until: { ProcessInfo.processInfo.systemUptime - start >= 3 }, timeout: 4)
clock.pause()
require(frames.count > 20, "continuous playback delivered too few frames")
require(frames.allSatisfy { validPTS.contains($0["displayedUs"] as! Int64) }, "playback returned an unknown source PTS")
var previous: Int64 = -1
for frame in frames {
    let time = frame["displayedUs"] as! Int64
    require(time >= previous, "playback image moved backwards")
    previous = time
}
require(Set(frames.map { $0["displayedUs"] as! Int64 }).count < frames.count,
    "VFR held frames did not receive drawing-clock ticks")
let countAfterPause = frames.count
_ = pump(until: { false }, timeout: 0.1)
require(frames.count == countAfterPause, "pause leaked frame callbacks")
var firstCancelled = false, secondCompleted = false
clock.seek(sourceTime: ticks[stamps.count / 2]) { result in
    if case .failure = result { firstCancelled = true }
}
clock.seek(sourceTime: ticks[0]) { _ in secondCompleted = true }
require(pump(until: { firstCancelled && secondCompleted }, timeout: 4), "superseded seek did not complete")
var finished = false, reachedEnd = false
clock.seek(sourceTime: ticks.last!) { response in
    if case .success = response { finished = true }
}
require(pump(until: { finished }, timeout: 4), "end seek failed")
try clock.play(onFrame: { _ in }, onEnded: { reachedEnd = true })
require(pump(until: { reachedEnd }, timeout: 3), "end event was not delivered")
clock.close(); clock.close()
let report: [String: Any] = ["qualification": "Shared native clock standalone; muted, no Flutter texture or annotation/export acceptance",
    "preparedAudioAttached": CommandLine.arguments.count == 5,
    "seeks": seeks, "heldClockSeek": heldSeek!, "frames": frames, "supersededSeekRejected": firstCancelled,
    "pauseCallbacksStopped": true, "endEventDelivered": reachedEnd, "heldFramesReceiveClockTicks": true]
try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: URL(fileURLWithPath: CommandLine.arguments[3]), options: .atomic)
print("Native playback clock contracts passed")
