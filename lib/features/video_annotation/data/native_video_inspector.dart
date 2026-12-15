import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../domain/contracts/video_inspector.dart';
import '../domain/video_source.dart';

class NativeVideoInspector implements VideoInspector {
  const NativeVideoInspector({required this.executablePath});
  final String executablePath;
  @override
  VideoInspection inspect(String path) =>
      _NativeInspection(executablePath, path);
}

class _NativeInspection implements VideoInspection {
  _NativeInspection(this.executablePath, this.path) {
    result = _run();
  }
  final String executablePath, path;
  @override
  late final Future<VideoSource> result;
  Process? _process;
  Directory? _workingDirectory;
  Timer? _killDeadline;
  bool _cancelled = false;
  static const maximumErrorBytes = 4096;
  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    final process = _process;
    if (process != null) {
      process.kill(ProcessSignal.sigterm);
      _killDeadline = Timer(
        const Duration(seconds: 2),
        () => process.kill(ProcessSignal.sigkill),
      );
    }
  }

  void _check() {
    if (_cancelled) throw StateError('Video inspection cancelled.');
  }

  Future<VideoSource> _run() async {
    try {
      final before = await File(path).stat();
      _check();
      if (before.type != FileSystemEntityType.file) {
        throw ArgumentError('Missing video source.');
      }
      final directory = await Directory.systemTemp.createTemp(
        'mbsketch-video-inspection-',
      );
      _workingDirectory = directory;
      _check();
      final metadataPath = '${directory.path}/metadata.json';
      final process = await Process.start(executablePath, [path, metadataPath]);
      _process = process;
      if (_cancelled) {
        process.kill(ProcessSignal.sigkill);
        _check();
      }
      final errors = <int>[];
      final stdoutDone = process.stdout.drain<void>();
      final stderrDone = process.stderr.forEach((chunk) {
        errors.addAll(chunk.take(maximumErrorBytes - errors.length));
      });
      final exitCode = await process.exitCode;
      await Future.wait([stdoutDone, stderrDone]);
      _check();
      if (exitCode != 0) {
        throw StateError(
          'Video inspection failed: ${utf8.decode(errors, allowMalformed: true)}',
        );
      }
      final after = await File(path).stat();
      _check();
      if (before.size != after.size ||
          before.modified != after.modified ||
          after.type != before.type) {
        throw StateError('Video source changed during inspection.');
      }
      final source = await _decodeOffThread(metadataPath, path);
      _check();
      return source;
    } finally {
      _killDeadline?.cancel();
      final process = _process;
      process?.kill(ProcessSignal.sigkill);
      if (process != null) await process.exitCode;
      _process = null;
      final directory = _workingDirectory;
      _workingDirectory = null;
      if (directory != null && await directory.exists()) {
        await directory.delete(recursive: true);
      }
    }
  }
}

VideoSource decodeVideoInspection(List<int> bytes, String path) {
  final value = jsonDecode(utf8.decode(bytes));
  if (value is! Map<String, dynamic> ||
      value['fingerprint'] is! String ||
      !RegExp(r'^[0-9a-f]{64}$').hasMatch(value['fingerprint'] as String) ||
      value['width'] is! int ||
      value['height'] is! int ||
      value['durationUs'] is! int ||
      value['originUs'] is! int ||
      value['hasAudio'] is! bool ||
      value['frameTimesUs'] is! List ||
      value['frameTicks'] is! List) {
    throw const FormatException('Invalid native video metadata.');
  }
  return VideoSource(
    path: path,
    fingerprint: value['fingerprint'] as String,
    width: value['width'] as int,
    height: value['height'] as int,
    duration: Duration(microseconds: value['durationUs'] as int),
    firstPresentationTime: Duration(microseconds: value['originUs'] as int),
    hasAudio: value['hasAudio'] as bool,
    frameTicks: (value['frameTicks'] as List).map((ticks) {
      if (ticks is! List ||
          ticks.length != 2 ||
          ticks[0] is! int ||
          ticks[1] is! int) {
        throw const FormatException('Invalid exact media timestamp.');
      }
      return SourceFrameTime(ticks[0] as int, ticks[1] as int);
    }),
    frameTimes: (value['frameTimesUs'] as List).map((time) {
      if (time is! int) throw const FormatException('Invalid frame timestamp.');
      return Duration(microseconds: time);
    }),
  );
}

Future<VideoSource> _decodeOffThread(String metadataPath, String sourcePath) =>
    Isolate.run(
      () async => decodeVideoInspection(
        await File(metadataPath).readAsBytes(),
        sourcePath,
      ),
    );
