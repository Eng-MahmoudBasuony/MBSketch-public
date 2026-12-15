import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../domain/contracts/tracking_engine.dart';
import '../domain/tracking_path.dart';
import '../domain/frame_transform.dart';
import '../domain/tracking_region.dart';
import 'native_tracking_result.dart';

class NativeTrackingInput {
  const NativeTrackingInput({
    required this.videoPath,
    required this.identity,
    required this.target,
    required this.viewport,
    this.anchorTransform,
  });
  final String videoPath;
  final TrackingIdentity identity;
  final TrackingRegion target, viewport;

  /// Document anchor -> requested start frame; identity for an initial segment.
  /// The resolved target rectangle belongs to that start frame, not frame zero.
  final FrameTransform? anchorTransform;
}

/// The composition root supplies a verified worker and resolves document assets.
/// No Python, Homebrew or UI resource is required by this process adapter.
class NativeTrackingEngine implements TrackingEngine {
  NativeTrackingEngine({required this.executable, required this.resolveInput});
  final String executable;
  final Future<NativeTrackingInput> Function(TrackingRequest) resolveInput;

  @override
  TrackingOperation begin(TrackingRequest request) => _NativeTrackingOperation(
    executable: executable,
    resolveInput: resolveInput,
    request: request,
  );
}

class _NativeTrackingOperation implements TrackingOperation {
  _NativeTrackingOperation({
    required this.executable,
    required this.resolveInput,
    required this.request,
  }) {
    result = _run();
  }
  final String executable;
  final Future<NativeTrackingInput> Function(TrackingRequest) resolveInput;
  final TrackingRequest request;
  @override
  late final Future<TrackingPath> result;
  Process? _process;
  Timer? _killTimer;
  bool _cancelled = false;
  static const cancellationGrace = Duration(seconds: 2);

  void _checkActive() {
    if (_cancelled) throw StateError('Tracking operation cancelled.');
  }

  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final process = _process;
    if (process == null) return;
    process.kill(ProcessSignal.sigterm);
    // If a decoder or native call stops responding, the owner still releases the
    // process. Its private working directory is removed in the async finally.
    _killTimer = Timer(
      cancellationGrace,
      () => process.kill(ProcessSignal.sigkill),
    );
  }

  Future<TrackingPath> _run() async {
    Directory? working;
    try {
      final input = await resolveInput(request);
      _checkActive();
      if (input.identity != request.identity) {
        throw StateError('Stale tracking input.');
      }
      final source = File(input.videoPath);
      final before = await source.stat();
      if (before.type != FileSystemEntityType.file) {
        throw StateError('Missing video source.');
      }
      working = await Directory.systemTemp.createTemp(
        'mbsketch-video-tracking-',
      );
      _checkActive();
      final requestFile = File('${working.path}/request.json');
      final resultFile = File('${working.path}/result.json');
      await requestFile.writeAsString(
        jsonEncode({
          'video': source.absolute.path,
          'target': input.target.toCoordinates(),
          'viewport': input.viewport.toCoordinates(),
          'startUs': request.start.inMicroseconds,
          'endUs': request.end.inMicroseconds,
        }),
      );
      _checkActive();
      final process = await Process.start(executable, [
        requestFile.path,
        resultFile.path,
      ]);
      _process = process;
      if (_cancelled) {
        process.kill(ProcessSignal.sigterm);
        _killTimer = Timer(
          cancellationGrace,
          () => process.kill(ProcessSignal.sigkill),
        );
      }
      // Drain both pipes even when cancelled; otherwise a worker can deadlock on
      // a full progress/error pipe. Diagnostics are bounded and never rendered.
      final output = process.stdout.drain<void>();
      final errors = _boundedDiagnostics(process.stderr);
      final exitCode = await process.exitCode;
      await output;
      final diagnostic = await errors;
      _process = null;
      _killTimer?.cancel();
      _checkActive();
      if (exitCode != 0) {
        throw StateError('Native tracking failed ($exitCode): $diagnostic');
      }
      final after = await source.stat();
      if (before.size != after.size ||
          before.modified != after.modified ||
          after.type != FileSystemEntityType.file) {
        throw StateError('Video changed during tracking.');
      }
      final path = await _decodeResult(
        resultFile.path,
        request,
        input.anchorTransform,
      );
      _checkActive();
      return path;
    } finally {
      _killTimer?.cancel();
      final process = _process;
      if (process != null) {
        process.kill(ProcessSignal.sigkill);
        await process.exitCode;
        _process = null;
      }
      if (working != null && await working.exists()) {
        await working.delete(recursive: true);
      }
    }
  }
}

Future<String> _boundedDiagnostics(Stream<List<int>> stream) async {
  const limit = 4096;
  final bytes = <int>[];
  await for (final chunk in stream) {
    final remaining = limit - bytes.length;
    if (remaining > 0) bytes.addAll(chunk.take(remaining));
  }
  return utf8.decode(bytes, allowMalformed: true);
}

// A separate helper scope captures only transferable input, never the process,
// timers, session controller or their subscriptions. File/JSON work stays off UI.
Future<TrackingPath> _decodeResult(
  String path,
  TrackingRequest request,
  FrameTransform? anchorTransform,
) => Isolate.run(
  () => decodeNativeTrackingResult(
    jsonDecode(File(path).readAsStringSync()),
    request,
    anchorTransform: anchorTransform,
  ),
);
