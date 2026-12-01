import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/document/domain/project.dart';
import '../domain/sync_document.dart';
import 'speech_engine.dart';
import 'whisper_result.dart';

SpeechTimingEngine createSpeechTimingEngine() => LocalWhisperTimingEngine();

const speechModelBytes = 574041195;
const speechModelDigest =
    '394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2';
const speechModelName = 'ggml-large-v3-turbo-q5_0.bin';
const speechModelUrl =
    'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin';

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
  int _epoch = 0;
  Process? _process;
  bool _analyzing = false;
  int? _ffmpegSession;
  HttpClient? _download;
  bool _closed = false;
  final Map<String, SpeechTranscript> _cache = {};
  String? _verifiedModelStamp;
  Future<bool>? _platformSupport;
  Future<bool> _supported() => _platformSupport ??= () async {
    if (nativeTest) return true;
    if (!Platform.isMacOS) return false;
    final result = await Process.run('/usr/sbin/sysctl', [
      '-n',
      'hw.optional.arm64',
    ]);
    return result.exitCode == 0 && '${result.stdout}'.trim() == '1';
  }();
  @override
  String get identity => 'whisper.cpp-1.8.7-large-v3-turbo-q5_0-word-segments';
  Future<Directory> _root() async {
    final support = supportDirectory ?? await getApplicationSupportDirectory();
    return Directory('${support.path}/Scene Sync').create(recursive: true);
  }

  Future<File> _model() async =>
      File(modelPath ?? '${(await _root()).path}/$speechModelName');
  @override
  Future<bool> ready() async {
    if (!await _supported()) return false;
    final f = await _model();
    if (!await f.exists()) return false;
    final stat = await f.stat();
    if (stat.size != speechModelBytes) return false;
    final stamp =
        '${f.path}:${stat.modified.microsecondsSinceEpoch}:${stat.size}';
    if (_verifiedModelStamp == stamp) return true;
    if (await compute(_fileDigest, f.path) != speechModelDigest) return false;
    _verifiedModelStamp = stamp;
    return true;
  }

  @override
  Future<void> prepare(void Function(double) progress) async {
    if (_closed || _download != null || _process != null || _analyzing) {
      throw StateError('Speech analysis is busy.');
    }
    if (!await _supported()) {
      throw const FormatException(
        'Local speech analysis requires a Mac with Apple Silicon.',
      );
    }
    final epoch = _epoch;
    final model = await _model();
    if (await ready()) return;
    final temporary = await (await _root()).createTemp('model-');
    final client = HttpClient();
    _download = client;
    try {
      final response = await (await client.getUrl(Uri.parse(speechModelUrl)))
          .close();
      if (response.statusCode != 200) {
        throw const FormatException('Could not download the speech model.');
      }
      final file = File('${temporary.path}/$speechModelName'),
          sink = File('${temporary.path}/$speechModelName').openWrite();
      var received = 0, lastProgress = 0;
      try {
        await for (final chunk in response) {
          if (_closed || epoch != _epoch) {
            throw StateError('Speech analysis cancelled.');
          }
          received += chunk.length;
          if (received > speechModelBytes) {
            throw const FormatException('Invalid speech model.');
          }
          sink.add(chunk);
          if (received - lastProgress >= 1024 * 1024) {
            lastProgress = received;
            progress(received / speechModelBytes);
          }
        }
      } finally {
        await sink.close();
      }
      final digest = await compute(_fileDigest, file.path);
      if (received != speechModelBytes || digest != speechModelDigest) {
        throw const FormatException('Invalid speech model.');
      }
      if (_closed || epoch != _epoch) {
        throw StateError('Speech analysis cancelled.');
      }
      await file.rename(model.path);
      progress(1);
    } finally {
      client.close(force: true);
      _download = null;
      await temporary.delete(recursive: true);
    }
  }

  Future<String> _executable() async {
    if (executablePath != null) return executablePath!;
    if (!Platform.isMacOS) {
      throw UnsupportedError('Local speech analysis requires macOS.');
    }
    final asset = Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID')
        ? 'whisper-macos-sandbox'
        : 'whisper-macos';
    if (Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID')) {
      final contents = File(Platform.resolvedExecutable).parent.parent;
      return '${contents.path}/Frameworks/App.framework/Resources/flutter_assets/assets/native_tools/whisper/$asset';
    }
    final root = await _root();
    final file = File('${root.path}/$asset');
    final bytes = (await rootBundle.load('assets/native_tools/whisper/$asset'))
        .buffer
        .asUint8List();
    const expected =
        '8c2116facb5e1c160acb4ae1db7b781d4890c039b35b44b10c2f987c46ac4fc2';
    if (sha256.convert(bytes).toString() != expected) {
      throw const FormatException('Invalid speech engine.');
    }
    if (!await file.exists() ||
        await compute(_fileDigest, file.path) != expected) {
      await file.writeAsBytes(bytes, flush: true);
      await Process.run('/bin/chmod', ['700', file.path]);
    }
    return file.path;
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
    final root = await _root();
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
      final executable = await _executable();
      if (_closed || epoch != _epoch) {
        throw StateError('Speech analysis cancelled.');
      }
      process = await Process.start(executable, [
        '-m',
        (await _model()).path,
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

Future<String> _fileDigest(String path) async =>
    (await sha256.bind(File(path).openRead()).first).toString();
