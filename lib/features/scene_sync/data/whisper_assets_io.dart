import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

const speechModelBytes = 574041195;
const speechModelDigest =
    '394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2';
const speechModelName = 'ggml-large-v3-turbo-q5_0.bin';
const speechModelUrl =
    'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin';

/// Owns the verified local files, independent of an inference session.
/// The engine owns the HTTP client and cancellation token.
final class WhisperAssets {
  WhisperAssets({
    this.supportDirectory,
    this.modelPath,
    this.executablePath,
    required this.nativeTest,
  });
  final Directory? supportDirectory;
  final String? executablePath, modelPath;
  final bool nativeTest;
  String? _verifiedModelStamp;
  Future<bool>? _platformSupport;
  Future<bool> supported() => _platformSupport ??= () async {
    if (nativeTest) return true;
    if (!Platform.isMacOS) return false;
    final result = await Process.run('/usr/sbin/sysctl', [
      '-n',
      'hw.optional.arm64',
    ]);
    return result.exitCode == 0 && '${result.stdout}'.trim() == '1';
  }();
  Future<Directory> root() async {
    final support = supportDirectory ?? await getApplicationSupportDirectory();
    return Directory('${support.path}/Scene Sync').create(recursive: true);
  }

  Future<File> model() async =>
      File(modelPath ?? '${(await root()).path}/$speechModelName');
  Future<bool> ready() async {
    if (!await supported()) return false;
    final f = await model();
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

  Future<void> install({
    required HttpClient client,
    required Directory temporary,
    required File model,
    required bool Function() cancelled,
    required void Function(double) progress,
  }) async {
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
        if (cancelled()) {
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
    if (cancelled()) {
      throw StateError('Speech analysis cancelled.');
    }
    await file.rename(model.path);
    progress(1);
  }

  Future<String> executable() async {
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
    final directory = await root();
    final file = File('${directory.path}/$asset');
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
}

Future<String> _fileDigest(String path) async =>
    (await sha256.bind(File(path).openRead()).first).toString();
