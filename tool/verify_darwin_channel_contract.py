"""Execute the actual Swift request dispatcher with media dependencies stubbed."""
import argparse
import pathlib
import subprocess
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'third_party/audioplayers_darwin/darwin/audioplayers_darwin/Sources/audioplayers_darwin/AudioplayersDarwinPlugin.swift'

STUBS = r'''
import Foundation
func require(_ value: Bool, _ message: String = "Channel contract failed") {
  if !value {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
  }
}
struct FlutterMethodCall { let method: String; let arguments: Any? }
typealias FlutterResult = (Any?) -> Void
struct FlutterError { let code: String; let message: String; let details: Any? }
let FlutterMethodNotImplemented = "not implemented"
func toCMTime(millis: Int) -> Int { millis }
enum ReleaseMode: String { case stop, release, loop }
class Events {
  func onLog(message: String) {}
  func onError(code: String, message: String, details: Any?) {}
}
class Player {
  var eventHandler = Events()
  var releaseMode = ReleaseMode.stop
  func pause() {}
  func resume() {}
  func stop() async {}
  func release() async {}
  func seek(time: Int) async {}
  func setSourceUrl(url: String, isLocal: Bool, mimeType: String?) async throws {}
  func getDuration() -> Int? { 4200 }
  func getCurrentPosition() -> Int? { 700 }
  func setVolume(volume: Double) {}
  func setPlaybackRate(playbackRate: Double) {}
  func dispose() async {}
}
class Dispatcher {
  var players = ["existing": Player()]
  func getPlayer(playerId: String) -> Player? { players[playerId] }
  func createPlayer(playerId: String) { players[playerId] = Player() }
  func invoke(_ method: String, _ args: Any?) async -> [Any?] {
    var replies: [Any?] = []
    await handleAsync(FlutterMethodCall(method: method, arguments: args), result: { replies.append($0) })
    return replies
  }
'''
CHECKS = r'''
}
@main struct Check {
  static func main() async {
    let dispatcher = Dispatcher()
    for method in ["getDuration", "getCurrentPosition", "pause", "resume", "stop", "release", "setPlayerMode", "unknown"] {
      let replies = await dispatcher.invoke(method, ["playerId": "existing"])
      require(replies.count == 1, "\(method) returned \(replies.count) replies")
      if method == "getDuration" { require(replies[0] as? Int == 4200) }
      if method == "getCurrentPosition" { require(replies[0] as? Int == 700) }
    }
    for args: Any? in [nil, [:], ["playerId": "missing"]] {
      let replies = await dispatcher.invoke("getDuration", args)
      require(replies.count == 1 && replies[0] is FlutterError)
    }
    for method in ["seek", "setVolume", "setPlaybackRate", "setReleaseMode", "setSourceUrl"] {
      let replies = await dispatcher.invoke(method, ["playerId": "existing"])
      require(replies.count == 1 && replies[0] is FlutterError)
    }
    let created = await dispatcher.invoke("create", ["playerId": "new"])
    require(created.count == 1 && dispatcher.players["new"] != nil)
    let disposed = await dispatcher.invoke("dispose", ["playerId": "new"])
    require(disposed.count == 1 && dispatcher.players["new"] == nil)
    print("Actual Swift dispatcher single-response contract passed.")
  }
}
'''


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--source', type=pathlib.Path, default=SOURCE)
    args = parser.parse_args()
    source = args.source.read_text()
    start = source.index('  @MainActor\n  private func handleAsync(_ call:')
    end = source.index('  @MainActor\n  func createPlayer', start)
    # Execute the production method verbatim, including the terminal default reply.
    with tempfile.TemporaryDirectory(prefix='darwin-response-contract-') as temp:
        swift = pathlib.Path(temp) / 'main.swift'
        binary = pathlib.Path(temp) / 'check'
        swift.write_text(STUBS + source[start:end] + CHECKS)
        subprocess.run(['swiftc', '-parse-as-library', str(swift), '-o', str(binary)], check=True)
        subprocess.run([str(binary)], check=True)


if __name__ == '__main__':
    main()
