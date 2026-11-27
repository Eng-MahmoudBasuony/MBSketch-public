// Private native selected-file publication gate; not the public workspace.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:mbsketch/features/video_annotation/application/video_mp4_encoder.dart';
import 'package:mbsketch/features/video_annotation/infrastructure/native_video_export_publisher.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: _Probe()));
}

// Only the path crosses the worker boundary, never the widget State or native
// publisher retained by the surrounding UI method's closure context.
Future<String> _fileDigest(String path) => Isolate.run(
  () async => (await sha256.bind(File(path).openRead()).first).toString(),
);

class _Output implements EncodedVideo {
  _Output(this.directory, this.path);
  final Directory directory;
  @override
  final String path;
  @override
  Future<void> close() => directory.delete(recursive: true);
}

class _Probe extends StatefulWidget {
  const _Probe();
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  bool busy = false;
  String status =
      'Publish the prepared MP4 fixture using the native Save panel.';
  Future<void> run() async {
    if (busy) return;
    setState(() => busy = true);
    final publisher = NativeVideoExportPublisher();
    _Output? output;
    final report = <String, Object?>{
      'qualification': 'Native selected-file streaming and grant teardown only; not export UI, render parity, continuous audio sync or performance acceptance',
    };
    try {
      final resources =
          '${File(Platform.resolvedExecutable).parent.parent.path}/Resources';
      final sourcePath = '$resources/probe.mov';
      final before = await _fileDigest(sourcePath);
      final directory = await Directory.systemTemp.createTemp(
        'video-export-publication-',
      );
      output = _Output(directory, '${directory.path}/encoded.mp4');
      await File(sourcePath).copy(output.path);
      final path = await publisher
          .publish(output, 'native-export-publication.mp4')
          .result;
      if (path == null) {
        throw StateError('Destination selection was cancelled.');
      }
      final after = await _fileDigest(sourcePath);
      if (before != after) throw StateError('Original MP4 fixture changed.');
      await publisher.close();
      await output.close();
      output = null;
      report.addAll({
        'sandbox': Platform.environment['APP_SANDBOX_CONTAINER_ID'] != null,
        'outputPath': path,
        'sourceSha256': before,
        'sourceUnchanged': true,
        'publisherReleased': true,
        'stagingReleased': true,
        'success': true,
      });
      setState(
        () => status =
            'Native publication completed; verify saved MP4 bytes externally.',
      );
    } catch (error, stack) {
      report.addAll({'success': false, 'error': '$error', 'stack': '$stack'});
    } finally {
      await publisher.close();
      await output?.close();
      final folder = Directory(
        '${Directory.systemTemp.path}/video-native-probe',
      );
      await folder.create(recursive: true);
      await File('${folder.path}/validation.json')
          .writeAsString(jsonEncode(report));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(status),
          FilledButton(
            onPressed: busy ? null : run,
            child: const Text('Save MP4 fixture'),
          ),
        ],
      ),
    ),
  );
}
