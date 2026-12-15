import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../domain/contracts/video_frame_decoder.dart';
import '../domain/video_source.dart';

class NativeVideoFrameDecoder implements VideoFrameDecoder {
  const NativeVideoFrameDecoder({required this.executablePath});
  final String executablePath;
  @override
  Future<VideoFrameReading> open(VideoSource source) async =>
      _NativeFrameReading(
        source,
        await Process.start(executablePath, [source.path]),
      );
}

class _NativeFrameReading implements VideoFrameReading {
  _NativeFrameReading(this.source, this.process)
    : output = StreamIterator(process.stdout) {
    errors = process.stderr.listen((chunk) {
      final remaining = maximumErrorBytes - _errors.length;
      if (remaining > 0) _errors.addAll(chunk.take(remaining));
    });
  }
  static const maximumFrameBytes = 256 * 1024 * 1024;
  static const maximumErrorBytes = 4096;
  final VideoSource source;
  final Process process;
  final StreamIterator<List<int>> output;
  late final StreamSubscription<List<int>> errors;
  final _errors = <int>[];
  List<int> _chunk = const [];
  int _offset = 0;
  bool _reading = false;
  bool _failed = false;
  Future<void>? _closing;
  DecodedVideoFrame? _cached;

  @override
  Future<DecodedVideoFrame> read(SourceFrameTime time) async {
    if (_closing != null) throw StateError('Video frame reader closed.');
    if (_failed) throw StateError('Video frame reader failed.');
    if (_reading) {
      throw StateError('Concurrent frame requests are unsupported.');
    }
    final relative = Duration(
      microseconds:
          time.microseconds - source.firstPresentationTime.inMicroseconds,
    );
    final index = source.frameIndexAt(relative);
    if (relative.isNegative ||
        relative >= source.duration ||
        source.frameTicks[index] != time) {
      throw ArgumentError(
        'Requested timestamp is not an indexed source frame.',
      );
    }
    final cached = _cached;
    if (cached?.time == time) return cached!;
    if (cached != null && cached.time.microseconds > time.microseconds) {
      throw ArgumentError('Export frame reading must be sequential.');
    }
    _reading = true;
    try {
      process.stdin.writeln(time.microseconds);
      await process.stdin.flush();
      final bytes = await _bytes(24);
      final header = ByteData.sublistView(bytes);
      if (ascii.decode(bytes.sublist(0, 4)) != 'FRAM') {
        throw const FormatException('Invalid video frame header.');
      }
      final width = header.getUint32(4, Endian.little),
          height = header.getUint32(8, Endian.little);
      final pts = header.getInt64(12, Endian.little),
          length = header.getUint32(20, Endian.little);
      if (width != source.width ||
          height != source.height ||
          pts != time.microseconds ||
          length != width * height * 4 ||
          length > maximumFrameBytes) {
        throw const FormatException(
          'Decoded frame does not match the inspected video.',
        );
      }
      final rgba = await _bytes(length);
      if (_closing != null) throw StateError('Video frame decoding cancelled.');
      return _cached = DecodedVideoFrame(
        time: time,
        width: width,
        height: height,
        rgba: rgba,
      );
    } catch (_) {
      // A partial/malformed packet cannot safely resume at another boundary.
      // The export owner must close this reader and start a fresh operation.
      _failed = true;
      rethrow;
    } finally {
      _reading = false;
    }
  }

  Future<Uint8List> _bytes(int count) async {
    final result = Uint8List(count);
    var written = 0;
    while (written < count) {
      if (_closing != null) throw StateError('Video frame decoding cancelled.');
      if (_offset == _chunk.length) {
        if (!await output.moveNext()) {
          throw StateError(
            'Video frame decoding ended early: ${utf8.decode(_errors, allowMalformed: true)}',
          );
        }
        _chunk = output.current;
        _offset = 0;
      }
      final remaining = count - written;
      final available = _chunk.length - _offset;
      final take = remaining < available ? remaining : available;
      result.setRange(written, written + take, _chunk, _offset);
      written += take;
      _offset += take;
    }
    return result;
  }

  @override
  Future<void> close() => _closing ??= _dispose();
  Future<void> _dispose() async {
    process.kill(ProcessSignal.sigterm);
    final deadline = Timer(
      const Duration(seconds: 2),
      () => process.kill(ProcessSignal.sigkill),
    );
    try {
      await process.exitCode;
      await output.cancel();
      await errors.cancel();
      try {
        await process.stdin.close();
      } on IOException {
        // We deliberately terminated the owned decoder; its input pipe may
        // already be closed by the OS. No user file is associated with this sink.
      }
      _cached = null;
      _chunk = const [];
    } finally {
      deadline.cancel();
    }
  }
}
