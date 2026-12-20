import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import '../../domain/drawing_style.dart';
import '../../domain/narration/video_script.dart';

/// Text goes through a private file, never through shell or voice options.
Future<Uint8List> localSpeech(String voice, String text) async {
  if (!Platform.isMacOS || !VideoScript.voices.contains(voice)) {
    throw const EditFailure('LOCAL_VOICE_UNAVAILABLE');
  }
  final dir = await Directory.systemTemp.createTemp('mbs-voice-');
  try {
    final source = await File('${dir.path}/line.txt').writeAsString(text);
    final wav = File('${dir.path}/line.wav');
    final process = await Process.start('/usr/bin/say', [
      '-v',
      voice,
      '-r',
      voice == 'Majed' ? '170' : '155',
      '-o',
      wav.path,
      '--file-format=WAVE',
      '--data-format=LEI16@24000',
      '-f',
      source.path,
    ]);
    unawaited(process.stdout.drain<void>());
    unawaited(process.stderr.drain<void>());
    final code = await process.exitCode.timeout(
      const Duration(seconds: 10),
      onTimeout: () async {
        process.kill(ProcessSignal.sigkill);
        await process.exitCode;
        return -1;
      },
    );
    if (code != 0 || !await wav.exists() || await wav.length() > 4000000) {
      throw const EditFailure('LOCAL_VOICE_UNAVAILABLE');
    }
    return await wav.readAsBytes();
  } on FileSystemException {
    throw const EditFailure('LOCAL_VOICE_UNAVAILABLE');
  } on ProcessException {
    throw const EditFailure('LOCAL_VOICE_UNAVAILABLE');
  } finally {
    await dir.delete(recursive: true);
  }
}
