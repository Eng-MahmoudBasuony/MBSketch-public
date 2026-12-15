import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';

import '../domain/audio/video_audio_mixer.dart';
import '../domain/audio/video_audio_plan.dart';

/// Native bundled FFmpeg does the PCM mixing. Unit/native-export qualification
/// can use the existing NATIVE_EXPORT_TEST CLI gate; production never needs it.
class NativeVideoAudioMixer implements VideoAudioMixer {
  const NativeVideoAudioMixer();
  @override
  VideoAudioMixPreparation prepare(VideoAudioPlan plan) =>
      _MixPreparation(plan);
}

class VideoAudioMixCancelled implements Exception {}

class _PreparedAudio implements PreparedVideoAudio {
  _PreparedAudio(this.directory, this.path);
  final Directory directory;
  @override
  final String path;
  Future<void>? _closing;
  @override
  Future<void> close() => _closing ??= _close();
  Future<void> _close() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}

class _MixPreparation implements VideoAudioMixPreparation {
  _MixPreparation(this.plan) {
    result = _run();
  }
  final VideoAudioPlan plan;
  @override
  late final Future<PreparedVideoAudio> result;
  bool _cancelled = false;
  int? _session;
  Process? _process;
  Timer? _killDeadline;
  Isolate? _decoder;
  SendPort? _decoderControl;
  Timer? _decoderDeadline;
  @override
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _decoderControl?.send('cancel');
    if (_decoder case final decoder?) {
      _decoderDeadline = Timer(const Duration(seconds: 2), () {
        decoder.kill(priority: Isolate.immediate);
      });
    }
    if (_session case final id?) unawaited(FFmpegKit.cancel(id));
    if (_process case final process?) {
      process.kill(ProcessSignal.sigterm);
      _killDeadline = Timer(
        const Duration(seconds: 2),
        () => process.kill(ProcessSignal.sigkill),
      );
    }
  }

  void _check() {
    if (_cancelled) throw VideoAudioMixCancelled();
  }

  Future<PreparedVideoAudio> _run() async {
    final directory = await Directory.systemTemp.createTemp(
      'mbsketch-video-audio-',
    );
    var transferred = false;
    try {
      _check();
      if (plan.inputs.isEmpty) throw StateError('No source audio to prepare.');
      final inputPaths = await _materialize(directory.path);
      _check();
      final output = '${directory.path}/mix.wav';
      final duration =
          plan.document.source.duration.inMicroseconds /
          Duration.microsecondsPerSecond;
      final args = <String>[
        '-hide_banner', '-loglevel', 'error', '-nostdin',
        for (final input in inputPaths) ...['-i', input],
        // The shared export filter reserves input zero for video. This audio
        // preparation remaps only input addresses, preserving lane labels.
        '-filter_complex',
        '${plan.filter.replaceAllMapped(RegExp(r'\[(\d+):a\]'), (m) => '[${int.parse(m[1]!) - 1}:a]')};[aout]apad=whole_dur=$duration[complete]',
        '-map',
        '[complete]',
        '-t',
        '$duration',
        '-c:a',
        'pcm_s16le',
        '-ar',
        '48000',
        '-ac',
        '${plan.document.drawingSettings.audioChannels}',
        output,
      ];
      if (const bool.fromEnvironment('NATIVE_EXPORT_TEST')) {
        final process = await Process.start('ffmpeg', args);
        _process = process;
        if (_cancelled) process.kill(ProcessSignal.sigkill);
        final logs = <int>[];
        final out = process.stdout.drain<void>();
        final errors = process.stderr.forEach(
          (chunk) => logs.addAll(chunk.take(4096 - logs.length)),
        );
        final code = await process.exitCode;
        await Future.wait([out, errors]);
        _check();
        if (code != 0) {
          throw StateError(
            'Native mix failed: ${utf8.decode(logs, allowMalformed: true)}',
          );
        }
      } else {
        final done = Completer<void>();
        final session = await FFmpegKit.executeWithArgumentsAsync(args, (_) {
          if (!done.isCompleted) done.complete();
        });
        _session = session.getSessionId();
        if (_cancelled) await FFmpegKit.cancel(_session!);
        await done.future;
        _check();
        if (!ReturnCode.isSuccess(await session.getReturnCode())) {
          throw StateError('Native audio mix failed.');
        }
      }
      if (!await File(output).exists() || await File(output).length() == 0) {
        throw StateError('Native mix produced no audio.');
      }
      _check();
      transferred = true;
      return _PreparedAudio(directory, output);
    } finally {
      _killDeadline?.cancel();
      _process = null;
      _session = null;
      if (!transferred && await directory.exists()) {
        await directory.delete(recursive: true);
      }
    }
  }

  Future<List<String>> _materialize(String directory) async {
    final messages = ReceivePort();
    final completed = Completer<Object>();
    final exited = Completer<void>();
    final subscription = messages.listen((message) {
      if (message is SendPort) {
        _decoderControl = message;
        if (_cancelled) message.send('cancel');
      } else if (message == null) {
        if (!exited.isCompleted) exited.complete();
        if (!completed.isCompleted) completed.complete('Decoder exited.');
      } else if (!completed.isCompleted) {
        completed.complete(message as Object);
      }
    });
    try {
      _decoder = await Isolate.spawn(
        _decodeAudioFiles,
        (
          messages.sendPort,
          [
            for (final input in plan.inputs)
              (path: input.externalPath, data: input.region.clip.data),
          ],
          directory,
        ),
        onExit: messages.sendPort,
        onError: messages.sendPort,
      );
      if (_cancelled) _decoder!.kill(priority: Isolate.immediate);
      final outcome = await completed.future;
      await exited.future;
      _check();
      if (outcome is! List<String>) {
        throw StateError('Audio preparation failed: $outcome');
      }
      return outcome;
    } finally {
      if (_decoder != null && !exited.isCompleted) {
        _decoder!.kill(priority: Isolate.immediate);
        await exited.future;
      }
      _decoderDeadline?.cancel();
      _decoderDeadline = null;
      _decoder = null;
      _decoderControl = null;
      await subscription.cancel();
      messages.close();
    }
  }
}

/// Owned worker exits before its preparation cleans up temporary media.
void _decodeAudioFiles(
  (SendPort, List<({String? path, String data})>, String) request,
) async {
  final (reply, inputs, directory) = request;
  final control = ReceivePort();
  var cancelled = false;
  control.listen((_) => cancelled = true);
  reply.send(control.sendPort);
  void check() {
    if (cancelled) throw VideoAudioMixCancelled();
  }

  try {
    reply.send(await _materializeFiles(inputs, directory, check));
  } catch (error) {
    reply.send(error.toString());
  } finally {
    control.close();
  }
}

Future<List<String>> _materializeFiles(
  List<({String? path, String data})> sources,
  String directory,
  void Function() check,
) async {
  final inputs = <String>[];
  for (var i = 0; i < sources.length; i++) {
    check();
    final input = sources[i];
    if (input.path case final path?) {
      inputs.add(path);
    } else {
      final path = '$directory/audio-$i.bin';
      final sink = File(path).openWrite();
      try {
        const encodedChunkLength = 65536;
        final encoded = input.data;
        Stream<String> chunks() async* {
          for (
            var offset = 0;
            offset < encoded.length;
            offset += encodedChunkLength
          ) {
            check();
            final end = offset + encodedChunkLength;
            yield encoded.substring(
              offset,
              end < encoded.length ? end : encoded.length,
            );
          }
        }

        await sink.addStream(base64.decoder.bind(chunks()));
        await sink.flush();
        check();
      } finally {
        await sink.close();
      }
      inputs.add(path);
    }
  }
  return inputs;
}
