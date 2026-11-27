import AVFoundation
import CoreVideo
import Foundation

/// Owns one AVPlayer clock and its displayed-frame output. All control calls and
/// callbacks run on the main queue; AV decoding remains native. No Dart frame
/// callback analyses video or prepares annotation geometry.
final class VideoFrameClock {
    struct Frame {
        let pixels: CVPixelBuffer
        let presentationUs: Int64
        let clockUs: Int64
    }
    enum Failure: Error { case invalidInput, notReady, noDisplayedFrame, closed }
    private let item: AVPlayerItem
    private let output: AVPlayerItemVideoOutput
    private let player: AVPlayer
    private let originUs: Int64
    private var statusObservation: NSKeyValueObservation?
    private var clockObservation: Any?
    private var endObservation: NSObjectProtocol?
    private var endCallback: (() -> Void)?
    private var generation = 0
    private var closed = false
    private var readiness: ((Result<Void, Error>) -> Void)?
    private var seekCompletion: ((Result<Frame, Error>) -> Void)?
    private var frameCallback: ((Frame) -> Void)?
    private var lastFrame: Frame?

    convenience init(url: URL, originUs: Int64) {
        self.init(asset: AVURLAsset(url: url), originUs: originUs)
    }

    init(asset: AVAsset, originUs: Int64) {
        self.originUs = originUs
        item = AVPlayerItem(asset: asset)
        output = AVPlayerItemVideoOutput(pixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        item.add(output)
        player = AVPlayer(playerItem: item)
        endObservation = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            guard let self = self, !self.closed else { return }
            let completion = self.endCallback
            self.pause()
            completion?()
        }
    }

    func prepare(_ completion: @escaping (Result<Void, Error>) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !closed else { completion(.failure(Failure.closed)); return }
        readiness?(.failure(Failure.notReady))
        readiness = completion
        statusObservation = item.observe(\.status, options: [.initial, .new]) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self = self, !self.closed, item.status != .unknown else { return }
                let completion = self.readiness
                self.readiness = nil
                self.statusObservation = nil
                completion?(item.status == .readyToPlay ? .success(()) : .failure(item.error ?? Failure.notReady))
            }
        }
    }

    func setVolume(_ volume: Float) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard volume.isFinite, (0...1).contains(volume), !closed else { throw Failure.invalidInput }
        player.volume = volume
    }

    func play(onFrame: @escaping (Frame) -> Void, onEnded: (() -> Void)? = nil) throws {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !closed, item.status == .readyToPlay else { throw Failure.notReady }
        frameCallback = onFrame
        endCallback = onEnded
        if clockObservation == nil {
            // This requests available native frames. The returned display PTS,
            // not this polling interval, addresses the prepared tracking index.
            clockObservation = player.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 120), queue: .main) { [weak self] time in
                guard let self = self, !self.closed else { return }
                if let decoded = self.readFrame(at: time) { self.lastFrame = decoded }
                if let frame = self.lastFrame, time.isNumeric {
                    // Video may hold a VFR frame. Ink/audio progress still uses
                    // this same AVPlayer clock; tracking uses the held image PTS.
                    self.frameCallback?(Frame(pixels: frame.pixels,
                        presentationUs: frame.presentationUs,
                        clockUs: Int64((time.seconds * 1_000_000).rounded()) - self.originUs))
                }
            }
        }
        player.play()
    }

    func pause() {
        dispatchPrecondition(condition: .onQueue(.main))
        player.pause()
        if let observer = clockObservation { player.removeTimeObserver(observer) }
        clockObservation = nil
        frameCallback = nil
        endCallback = nil
    }

    /// Capture the actual stopped clock, including time elapsed since the last
    /// observer packet. Tracking remains addressed to the displayed image PTS.
    func pauseSnapshot() throws -> Frame {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !closed, item.status == .readyToPlay else { throw Failure.notReady }
        pause()
        let time = player.currentTime()
        if let decoded = readFrame(at: time) { lastFrame = decoded }
        guard let frame = lastFrame, time.isNumeric else { throw Failure.noDisplayedFrame }
        let snapshot = Frame(pixels: frame.pixels,
            presentationUs: frame.presentationUs,
            clockUs: Int64((time.seconds * 1_000_000).rounded()) - originUs)
        lastFrame = snapshot
        return snapshot
    }

    /// Seek publishes only a decoded frame. A newer seek or close completes the
    /// prior request as cancelled and prevents old pixels from being published.
    func seek(sourceTime: CMTime, completion: @escaping (Result<Frame, Error>) -> Void) {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !closed, sourceTime.isNumeric, item.status == .readyToPlay else {
            completion(.failure(Failure.invalidInput)); return
        }
        pause()
        generation += 1
        let token = generation
        seekCompletion?(.failure(Failure.notReady))
        seekCompletion = completion
        // Use the source rational PTS. Reconstructing it from rounded
        // microseconds can seek just before a 30/60-fps boundary.
        let requested = sourceTime
        player.seek(to: requested, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] success in
            DispatchQueue.main.async {
                guard let self = self, !self.closed, self.generation == token else { return }
                guard success else { self.finishSeek(.failure(Failure.noDisplayedFrame)); return }
                self.decodeSeek(token: token, deadline: ProcessInfo.processInfo.systemUptime + 2)
            }
        }
    }

    private func decodeSeek(token: Int, deadline: TimeInterval) {
        guard !closed, generation == token else { return }
        if let frame = readFrame(at: player.currentTime()) {
            lastFrame = frame
            finishSeek(.success(frame))
        } else if ProcessInfo.processInfo.systemUptime >= deadline {
            finishSeek(.failure(Failure.noDisplayedFrame))
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(5)) { [weak self] in
                self?.decodeSeek(token: token, deadline: deadline)
            }
        }
    }

    private func finishSeek(_ result: Result<Frame, Error>) {
        let completion = seekCompletion
        seekCompletion = nil
        completion?(result)
    }

    private func readFrame(at time: CMTime) -> Frame? {
        var displayed = CMTime.invalid
        guard let pixels = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: &displayed),
              displayed.isNumeric, time.isNumeric else { return nil }
        return Frame(pixels: pixels,
            presentationUs: Int64((displayed.seconds * 1_000_000).rounded()) - originUs,
            clockUs: Int64((time.seconds * 1_000_000).rounded()) - originUs)
    }

    func close() {
        dispatchPrecondition(condition: .onQueue(.main))
        guard !closed else { return }
        closed = true
        generation += 1
        pause()
        statusObservation = nil
        if let observer = endObservation { NotificationCenter.default.removeObserver(observer) }
        endObservation = nil
        let ready = readiness
        readiness = nil
        ready?(.failure(Failure.closed))
        finishSeek(.failure(Failure.closed))
        lastFrame = nil
        item.remove(output)
        player.replaceCurrentItem(with: nil)
    }
}


/// A prepared PCM mix replaces source audio in the same native player item.
/// Copying the original video track at its own time range preserves rational
/// source PTS; the mix starts at the document's normalized media origin.
enum VideoAudioComposition {
    static func prepare(videoURL: URL, audioURL: URL, originUs: Int64) async throws -> AVAsset {
        let video = AVURLAsset(url: videoURL), audio = AVURLAsset(url: audioURL)
        guard let sourceVideo = try await video.loadTracks(withMediaType: .video).first,
              let sourceAudio = try await audio.loadTracks(withMediaType: .audio).first else {
            throw VideoFrameClock.Failure.invalidInput
        }
        let videoRange = try await sourceVideo.load(.timeRange)
        let duration = try await video.load(.duration)
        let audioRange = try await sourceAudio.load(.timeRange)
        let origin = CMTime(value: originUs, timescale: 1_000_000)
        let mixDuration = CMTimeSubtract(duration, origin)
        guard originUs >= 0, mixDuration.isNumeric, mixDuration.seconds > 0,
              audioRange.duration.seconds + 1.0 / 48000 >= mixDuration.seconds else {
            throw VideoFrameClock.Failure.invalidInput
        }
        try Task.checkCancellation()
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video,
                  preferredTrackID: kCMPersistentTrackID_Invalid),
              let audioTrack = composition.addMutableTrack(withMediaType: .audio,
                  preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw VideoFrameClock.Failure.invalidInput
        }
        videoTrack.naturalTimeScale = try await sourceVideo.load(.naturalTimeScale)
        videoTrack.preferredTransform = try await sourceVideo.load(.preferredTransform)
        try videoTrack.insertTimeRange(videoRange, of: sourceVideo, at: videoRange.start)
        try audioTrack.insertTimeRange(CMTimeRange(start: audioRange.start, duration: mixDuration),
            of: sourceAudio, at: origin)
        try Task.checkCancellation()
        return composition
    }
}
