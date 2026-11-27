// Private headless macOS app proof. Uses only an authored video in its own bundle
// and its own sandbox Documents directory; no user file grants are assumed.
import AppKit
import Foundation

final class Probe: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.global(qos: .userInitiated).async { self.runProof() }
    }
    private func execute(_ helper: URL, _ args: [String]) throws {
        let process = Process()
        process.executableURL = helper
        process.arguments = args
        let errors = Pipe()
        process.standardError = errors
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        let deadline = DispatchWorkItem { if process.isRunning { kill(process.processIdentifier, SIGKILL) } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 40, execute: deadline)
        defer { deadline.cancel(); if process.isRunning { process.terminate(); process.waitUntilExit() } }
        let error = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw NSError(domain: "SandboxProbe", code: Int(process.terminationStatus), userInfo: [NSLocalizedDescriptionKey: String(data: error, encoding: .utf8) ?? "helper failure"])
        }
    }
    private func runProof() {
        var report: [String: Any] = ["qualification": "Own-bundle input sandbox helper proof only; no user picker/security bookmark, Flutter playback or full feature acceptance"]
        let files = FileManager.default
        let directory = files.urls(for: .documentDirectory, in: .userDomainMask)[0]
        do {
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            let resources = Bundle.main.resourceURL!
            let helpers = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers")
            let source = resources.appendingPathComponent("browser-scroll.mov")
            let metadata = directory.appendingPathComponent("metadata.json")
            let tracking = directory.appendingPathComponent("tracking.json")
            // Fresh per-run owned files; never clean an unrelated user's paths.
            if files.fileExists(atPath: metadata.path) || files.fileExists(atPath: tracking.path) {
                throw NSError(domain: "SandboxProbe", code: 1, userInfo: [NSLocalizedDescriptionKey: "Fresh sandbox input/output expected"])
            }
            try execute(helpers.appendingPathComponent("video-source-inspector"), [source.path, metadata.path])
            let index = try JSONSerialization.jsonObject(with: Data(contentsOf: metadata)) as! [String: Any]
            let request = directory.appendingPathComponent("request.json")
            let input: [String: Any] = ["video": source.path, "target": [160, 593, 730, 35], "viewport": [0, 85, 1182, 875]]
            try JSONSerialization.data(withJSONObject: input).write(to: request, options: .atomic)
            try execute(helpers.appendingPathComponent("video-tracking-worker"), [request.path, tracking.path])
            let path = try JSONSerialization.jsonObject(with: Data(contentsOf: tracking)) as! [String: Any]
            let samples = path["samples"] as! [[String: Any]]
            let stamps = index["frameTimesUs"] as! [NSNumber]
            report["samples"] = samples.count
            report["ptsMatch"] = samples.map { ($0["timeUs"] as! NSNumber).int64Value } == stamps.map { $0.int64Value }
            report["allValid"] = samples.allSatisfy { ($0["status"] as? String) == "valid" }
            report["fingerprint"] = index["fingerprint"]
            report["success"] = (report["ptsMatch"] as! Bool) && (report["allValid"] as! Bool)
        } catch {
            report["success"] = false
            report["error"] = String(describing: error)
        }
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: directory.appendingPathComponent("validation.json"), options: .atomic)
        }
        DispatchQueue.main.async { NSApplication.shared.terminate(nil) }
    }
}
let delegate = Probe()
let application = NSApplication.shared
application.setActivationPolicy(.prohibited)
application.delegate = delegate
application.run()
