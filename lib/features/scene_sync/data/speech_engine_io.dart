import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/foundation.dart';

import '../../../core/document/domain/project.dart';
import '../domain/sync_document.dart';
import 'speech_engine.dart';
import 'whisper_result.dart';
import 'whisper_assets_io.dart';

export 'whisper_assets_io.dart'
    show speechModelBytes, speechModelDigest, speechModelName, speechModelUrl;

SpeechTimingEngine createSpeechTimingEngine() => LocalWhisperTimingEngine();

String _fingerprint(List<Object> fields) =>
    sha256.convert(utf8.encode(jsonEncode(fields))).toString();

/// Composition owns this engine. Inference is an owned child process, PCM
/// decoding uses native ffmpeg, JSON/hashing use a worker isolate. Playback never
/// calls this service. Only successful small transcripts are cached (12 entries).
class LocalWhisperTimingEngine implements SpeechTimingEngine {
  LocalWhisperTimingEngine({
    this.supportDirectory,
    this.executablePath,
    this.modelPath,
    this.nativeTest = false,
  });
  final Directory? supportDirectory;
  final String? executablePath, modelPath;
  final bool nativeTest;

  late final _assets = WhisperAssets(
    supportDirectory: supportDirectory,
    modelPath: modelPath,
    executablePath: executablePath,
    nativeTest: nativeTest,
  );
  int _epoch = 0;
  Process? _process;
  bool _analyzing = false;
  int? _ffmpegSession;
  HttpClient? _download;
  bool _closed = false;
  final Map<String, SpeechTranscript> _cache = {};
  @override
  String get identity => 'whisper.cpp-1.8.7-large-v3-turbo-q5_0-word-segments';

  @override
  Future<bool> ready() => _assets.ready();

  @override
  Future<void> prepare(void Function(double) progress) async {
    if (_closed || _download != null || _process != null || _analyzing) {
      throw StateError('Speech analysis is busy.');
    }
    if (!await _assets.supported()) {
      throw const FormatException(
        'Local speech analysis requires a Mac with Apple Silicon.',
      );
    }
    final epoch = _epoch;
    final model = await _assets.model();
    if (await ready()) return;
    final temporary = await (await _assets.root()).createTemp('model-');
    final client = HttpClient();
    _download = client;
    try {
      await _assets.install(
        client: client,
        temporary: temporary,
        model: model,
        progress: progress,
        cancelled: () => _closed || epoch != _epoch,
      );
    } finally {
      client.close(force: true);
      _download = null;
      await temporary.delete(recursive: true);
    }
  }

  @override
  Future<SpeechTranscript> analyze(
    SceneAudioClip clip, {
    required String language,
    String vocabulary = '',
  }) async {
    if (_analyzing) throw StateError('Speech analysis is busy.');
    _analyzing = true;
    try {
      return await _analyze(clip, language: language, vocabulary: vocabulary);
    } finally {
      _analyzing = false;
    }
  }

  Future<SpeechTranscript> _analyze(
    SceneAudioClip clip, {
    required String language,
    required String vocabulary,
  }) async {
    if (_closed ||
        _process != null ||
        _download != null ||
        _ffmpegSession != null) {
      throw StateError('Speech analysis is busy.');
    }
    if (!{'auto', 'ar', 'en'}.contains(language)) {
      throw const FormatException('Invalid speech language.');
    }
    if (clip.duration <= 0 || !clip.duration.isFinite || clip.duration > 3600) {
      throw const FormatException('Invalid audio timing.');
    }
    final epoch = _epoch;
    if (!await ready()) {
      throw const FormatException('Download the local speech model first.');
    }
    final key = await compute(_fingerprint, <Object>[
      identity,
      speechModelDigest,
      clip.clip.data,
      clip.clip.trimStart,
      clip.clip.trimEnd,
      clip.sourceDuration,
      clip.start,
      language,
      vocabulary,
    ]);
    if (_closed || epoch != _epoch) {
      throw StateError('Speech analysis cancelled.');
    }
    final cached = _cache[key];
    if (cached != null) return cached;
    final root = await _assets.root();
    final disk = File('${root.path}/transcript-$key.json');
    if (await disk.exists()) {
      try {
        final cached = SpeechTranscript.fromJson(
          Map<String, dynamic>.from(jsonDecode(await disk.readAsString())),
        );
        if (cached.fingerprint == key && cached.engine == identity) {
          _remember(key, cached);
          return cached;
        }
      } catch (_) {
        /* Invalid or interrupted cache is regenerated. */
      }
    }
    final temp = await root.createTemp('analysis-');
    Process? process;
    try {
      final input = File('${temp.path}/input.audio'),
          wave = File('${temp.path}/input.wav');
      await input.writeAsBytes(await compute(base64Decode, clip.clip.data));
      final args = [
        '-v',
        'error',
        '-ss',
        '${clip.clip.trimStart}',
        '-i',
        input.path,
        '-t',
        '${clip.duration}',
        '-vn',
        '-ac',
        '1',
        '-ar',
        '16000',
        '-c:a',
        'pcm_s16le',
        wave.path,
      ];
      if (nativeTest) {
        final result = await Process.run('ffmpeg', args);
        if (result.exitCode != 0) {
          throw const FormatException('Could not analyze the recording.');
        }
      } else {
        final done = Completer<bool>();
        final session = await FFmpegKit.executeWithArgumentsAsync(args, (
          s,
        ) async {
          if (!done.isCompleted) {
            done.complete(ReturnCode.isSuccess(await s.getReturnCode()));
          }
        });
        _ffmpegSession = session.getSessionId();
        if (epoch != _epoch) await FFmpegKit.cancel(_ffmpegSession);
        if (!await done.future.timeout(const Duration(minutes: 2))) {
          throw const FormatException('Could not analyze the recording.');
        }
        _ffmpegSession = null;
      }
      if (_closed || epoch != _epoch) {
        throw StateError('Speech analysis cancelled.');
      }
      final executable = await _assets.executable();
      if (_closed || epoch != _epoch) {
        throw StateError('Speech analysis cancelled.');
      }
      process = await Process.start(executable, [
        '-m',
        (await _assets.model()).path,
        '-f',
        wave.path,
        '-l',
        language,
        '-ml',
        '1',
        '-sow',
        '-ojf',
        '-of',
        '${temp.path}/result',
        '-t',
        '4',
        '-np',
        if (vocabulary.isNotEmpty) ...['--prompt', vocabulary],
      ]);
      _process = process;
      if (_closed || epoch != _epoch) process.kill();
      final stdout = process.stdout.drain<void>(),
          stderr = process.stderr.drain<void>();
      final code = await process.exitCode.timeout(const Duration(minutes: 15));
      await Future.wait([stdout, stderr]);
      if (_closed || epoch != _epoch) {
        throw StateError('Speech analysis cancelled.');
      }
      if (code != 0) {
        throw const FormatException('Could not analyze the recording.');
      }
      final raw = await File('${temp.path}/result.json').readAsString();
      final transcript = await compute(_parse, <String, dynamic>{
        'raw': raw,
        'start': clip.start,
        'end': clip.start + clip.duration,
        'engine': identity,
        'fingerprint': key,
      });
      if (_closed || epoch != _epoch) {
        throw StateError('Speech analysis cancelled.');
      }
      await disk.writeAsString(jsonEncode(transcript.toJson()), flush: true);
      final entries = await root
          .list()
          .where((e) => e is File && e.path.contains('/transcript-'))
          .toList();
      if (entries.length > 12) {
        entries.sort((a, b) => a.path.compareTo(b.path));
        for (final old
            in entries
                .where((e) => e.path != disk.path)
                .take(entries.length - 12)) {
          await old.delete();
        }
      }
      _remember(key, transcript);
      return transcript;
    } finally {
      process?.kill();
      if (identical(_process, process)) _process = null;
      if (_ffmpegSession != null) await FFmpegKit.cancel(_ffmpegSession);
      _ffmpegSession = null;
      await temp.delete(recursive: true);
    }
  }

  void _remember(String key, SpeechTranscript transcript) {
    if (_cache.length >= 12) _cache.remove(_cache.keys.first);
    _cache[key] = transcript;
  }

  @override
  Future<void> cancel() async {
    _epoch++;
    _process?.kill();
    _download?.close(force: true);
    if (_ffmpegSession != null) await FFmpegKit.cancel(_ffmpegSession);
  }

  @override
  Future<void> close() async {
    _closed = true;
    await cancel();
    _cache.clear();
  }
}

SpeechTranscript _parse(Map<String, dynamic> input) => parseWhisperResult({
  ...input,
  'result': jsonDecode(input['raw'] as String),
});
