// Private sandbox qualification of the actual picker and inherited inspector.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_media_access.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_inspector.dart';

final status = ValueNotifier('Waiting for owned video selection');
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: ValueListenableBuilder(
            valueListenable: status,
            builder: (_, value, _) => Text(value),
          ),
        ),
      ),
    ),
  );
  unawaited(probe());
}

Future<void> probe() async {
  final access = NativeVideoMediaAccess();
  final root = await Directory(
    '${Directory.systemTemp.path}/media-access-probe',
  ).create(recursive: true);
  final bookmarkFile = File('${root.path}/bookmark.txt');
  final reopening = await bookmarkFile.exists();
  final result = <String, Object?>{
    'sandbox': Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID'),
    'reopening': reopening,
  };
  try {
    final grant = reopening
        ? await access.restore(await bookmarkFile.readAsString())
        : await access.chooseVideo();
    if (grant == null) throw StateError('Video selection cancelled.');
    try {
      final inspector = NativeVideoInspector(
        executablePath:
            '${File(Platform.resolvedExecutable).parent.path}/../Helpers/video-source-inspector',
      );
      final source = await inspector.inspect(grant.path).result;
      result.addAll({
        'success': true,
        'fingerprint': source.fingerprint,
        'durationUs': source.duration.inMicroseconds,
        'width': source.width,
        'height': source.height,
        'frames': source.frameTimes.length,
        'sourceNotWrittenByProbe': true,
      });
      await bookmarkFile.writeAsString(grant.bookmark);
      status.value = 'External selected video and native inspector passed';
    } finally {
      await grant.close();
    }
  } catch (error, stack) {
    result.addAll({'success': false, 'error': '$error', 'stack': '$stack'});
    status.value = 'Media grant proof failed: $error';
  } finally {
    await access.close();
    await File('${root.path}/${reopening ? 'reopened' : 'selected'}.json')
        .writeAsString(const JsonEncoder.withIndent('  ').convert(result));
  }
}
