import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Reads the selected top-level stream, not duplicate streams inside programs
/// or stream groups. CSV writers can include those additional records.
int exportedVideoFrameCount(String output) {
  final document = jsonDecode(output) as Map<String, dynamic>;
  final streams = (document['streams'] as List).cast<Map<String, dynamic>>();
  final video = streams.singleWhere(
    (stream) => stream['codec_type'] == 'video',
  );
  final frames = video['nb_frames'];
  if (frames is! String || !RegExp(r'^[0-9]+$').hasMatch(frames)) {
    throw FormatException('Missing or invalid video frame count', output);
  }
  return int.parse(frames);
}

/// Opt-in evidence for real native exports; never substitutes for assertions.
/// CI retains the media and complete probe output before a failing assertion
/// removes the test's temporary directory.
Future<void> retainExportProbeEvidence(
  File file, {
  required String name,
  required List<String> probeArguments,
  required ProcessResult probe,
  bool h264 = false,
}) async {
  final requested = Platform.environment['CI_DIAGNOSTICS_DIR'];
  if (requested == null && Platform.environment['CI'] != 'true') return;
  final root = Directory(requested ?? 'artifacts/hosted-quality/export-probes');
  await root.create(recursive: true);
  final directory = await root.createTemp('$name-');
  final media = await file.copy(
    '${directory.path}/${file.uri.pathSegments.last}',
  );
  final receipt = <String, Object?>{
    'media': media.path,
    'mediaBytes': await media.length(),
    'originalProbe': {
      'executable': 'ffprobe',
      'arguments': probeArguments,
      'exitCode': probe.exitCode,
      'stdout': probe.stdout,
      'stderr': probe.stderr,
    },
  };
  final commands = <String, (String, List<String>)>{
    'ffmpeg-version': ('ffmpeg', ['-version']),
    'ffprobe-version': ('ffprobe', ['-version']),
    'streams': (
      'ffprobe',
      ['-v', 'error', '-show_streams', '-of', 'json', media.path],
    ),
    'legacy-frame-csv': (
      'ffprobe',
      [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=nb_frames',
        '-of',
        'csv=p=0',
        media.path,
      ],
    ),
    if (h264) ...{
      'first-frame': (
        'ffprobe',
        [
          '-v',
          'error',
          '-select_streams',
          'v:0',
          '-read_intervals',
          '%+#1',
          '-show_frames',
          '-of',
          'json',
          media.path,
        ],
      ),
      'h264-vui': (
        'ffmpeg',
        [
          '-hide_banner',
          '-v',
          'trace',
          '-i',
          media.path,
          '-map',
          '0:v:0',
          '-c:v',
          'copy',
          '-bsf:v',
          'trace_headers',
          '-frames:v',
          '1',
          '-an',
          '-f',
          'null',
          '-',
        ],
      ),
    },
  };
  for (final entry in commands.entries) {
    receipt[entry.key] = await _diagnostic(entry.value.$1, entry.value.$2);
  }
  await File('${directory.path}/probes.json')
      .writeAsString(const JsonEncoder.withIndent('  ').convert(receipt));
  // Keep the original structured response as a directly inspectable artifact.
  await File('${directory.path}/original-probe.json')
      .writeAsString(probe.stdout as String);
  stdout.writeln('Native export probe evidence: ${directory.path}');
}

Future<Map<String, Object?>> _diagnostic(String tool, List<String> args) async {
  final result = <String, Object?>{'executable': tool, 'arguments': args};
  try {
    final process = await Process.start(tool, args);
    // Drain both pipes even after the bounded retained-output limit.
    Future<String> read(Stream<List<int>> stream) async {
      final bytes = <int>[];
      await for (final chunk in stream) {
        final remaining = 1024 * 1024 - bytes.length;
        if (remaining > 0) bytes.addAll(chunk.take(remaining));
      }
      return utf8.decode(bytes, allowMalformed: true);
    }

    final stdout = read(process.stdout), stderr = read(process.stderr);
    var timedOut = false;
    result['exitCode'] = await process.exitCode.timeout(
      const Duration(seconds: 5),
      onTimeout: () {
        timedOut = true;
        process.kill(ProcessSignal.sigkill);
        return process.exitCode;
      },
    );
    result['timedOut'] = timedOut;
    result['stdout'] = await stdout;
    result['stderr'] = await stderr;
    result['retainedBytesPerPipeLimit'] = 1024 * 1024;
  } catch (error) {
    result['error'] = error.toString();
  }
  return result;
}
