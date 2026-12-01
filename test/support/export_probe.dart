import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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

typedef Mp4ColorDescription = ({
  int primaries,
  int transfer,
  int matrix,
  bool fullRange,
});

/// Reads colr only from actual AVC visual sample entries. Never scans mdat or
/// arbitrary payloads for matching bytes, which could hide missing metadata.
List<Mp4ColorDescription> mp4AvcColorDescriptions(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  Iterable<_Box> children(_Box parent, String type, [int skip = 0]) => _boxes(
    data,
    parent.payload + skip,
    parent.end,
  ).where((box) => box.type == type);
  Iterable<_Box> descend(Iterable<_Box> parents, String type) =>
      parents.expand((parent) => children(parent, type));
  var boxes = children(_Box('', 0, bytes.length), 'moov');
  for (final type in ['trak', 'mdia', 'minf', 'stbl', 'stsd']) {
    boxes = descend(boxes, type);
  }
  final colors = <Mp4ColorDescription>[];
  for (final stsd in boxes) {
    if (stsd.end - stsd.payload < 8) {
      throw const FormatException('Truncated stsd header');
    }
    final entries = _boxes(data, stsd.payload + 8, stsd.end).toList();
    if (entries.length != data.getUint32(stsd.payload + 4)) {
      throw const FormatException('Invalid stsd entry count');
    }
    for (final sample in entries.where(
      (box) => box.type == 'avc1' || box.type == 'avc3',
    )) {
      if (sample.end - sample.payload < 78) {
        throw const FormatException('Truncated AVC visual sample entry');
      }
      final descriptions = children(sample, 'colr', 78).toList();
      if (descriptions.length != 1) {
        throw const FormatException(
          'Every AVC sample entry must have one color description',
        );
      }
      for (final colr in descriptions) {
        if (colr.end - colr.payload != 11 ||
            data.getUint32(colr.payload) != 0x6e636c78) {
          throw const FormatException('Expected an nclx color description');
        }
        colors.add((
          primaries: data.getUint16(colr.payload + 4),
          transfer: data.getUint16(colr.payload + 6),
          matrix: data.getUint16(colr.payload + 8),
          fullRange: data.getUint8(colr.payload + 10) & 0x80 != 0,
        ));
      }
    }
  }
  return colors;
}

class _Box {
  const _Box(this.type, this.payload, this.end);
  final String type;
  final int payload, end;
}

Iterable<_Box> _boxes(ByteData data, int start, int end) sync* {
  for (var offset = start; offset < end;) {
    if (end - offset < 8) {
      throw const FormatException('Truncated MP4 box header');
    }
    final type = String.fromCharCodes([
      for (var i = offset + 4; i < offset + 8; i++) data.getUint8(i),
    ]);
    var size = data.getUint32(offset), header = 8;
    if (size == 1) {
      if (end - offset < 16) {
        throw const FormatException('Truncated extended MP4 box header');
      }
      size = data.getUint64(offset + 8);
      header = 16;
    } else if (size == 0) {
      size = end - offset;
    }
    if (size < header || size > end - offset) {
      throw const FormatException('MP4 box exceeds its parent boundary');
    }
    yield _Box(type, offset + header, offset + size);
    offset += size;
  }
}

/// Opt-in evidence for real native exports; never substitutes for assertions.
/// CI retains the media and bounded probe output before a failing assertion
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
          '%+#8',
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
    final result = await _diagnostic(entry.value.$1, entry.value.$2);
    if (entry.key == 'first-frame' && result['exitCode'] == 0) {
      try {
        final document =
            jsonDecode(result['stdout'] as String) as Map<String, dynamic>;
        final frames = (document['frames'] as List).where(
          (frame) => frame['media_type'] == 'video',
        );
        result['decodedVideoFrames'] = frames.length;
        result['hasDecodedVideoFrame'] = frames.isNotEmpty;
      } catch (error) {
        result['frameEvidenceError'] = error.toString();
        result['hasDecodedVideoFrame'] = false;
      }
    }
    receipt[entry.key] = result;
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
    Future<({String text, int totalBytes, bool truncated})> read(
      Stream<List<int>> stream,
    ) async {
      final bytes = <int>[];
      var total = 0;
      await for (final chunk in stream) {
        total += chunk.length;
        final remaining = 1024 * 1024 - bytes.length;
        if (remaining > 0) bytes.addAll(chunk.take(remaining));
      }
      return (
        text: utf8.decode(bytes, allowMalformed: true),
        totalBytes: total,
        truncated: total > bytes.length,
      );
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
    final out = await stdout, err = await stderr;
    result['stdout'] = out.text;
    result['stdoutBytes'] = out.totalBytes;
    result['stdoutTruncated'] = out.truncated;
    result['stderr'] = err.text;
    result['stderrBytes'] = err.totalBytes;
    result['stderrTruncated'] = err.truncated;
    result['retainedBytesPerPipeLimit'] = 1024 * 1024;
  } catch (error) {
    result['error'] = error.toString();
  }
  return result;
}
