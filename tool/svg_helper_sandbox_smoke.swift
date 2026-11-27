import Foundation

// Runs as an actual sandboxed app, not a Flutter test host.
let resources = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources")
let work = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent(UUID().uuidString)
do {
    try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: work) }
    let input = work.appendingPathComponent("input.png")
    let output = work.appendingPathComponent("output.svg")
    try FileManager.default.copyItem(at: resources.appendingPathComponent("input.png"), to: input)
    let process = Process()
    process.executableURL = resources.appendingPathComponent("vtracer")
    process.arguments = ["--input", input.path, "--output", output.path,
                         "--colormode", "color", "--mode", "spline"]
    try process.run()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { exit(2) }
    let svg = try String(contentsOf: output, encoding: .utf8)
    guard svg.contains("<path"), !svg.contains("<image") else { exit(3) }
    print("SANDBOX_VECTOR_PATHS_OK")
} catch {
    fputs("Sandbox SVG smoke failed: \(error)\n", stderr)
    exit(1)
}
