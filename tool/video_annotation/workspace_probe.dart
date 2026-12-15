// Private signed-sandbox UI qualification entrypoint. Never the public app home.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mbsketch/core/media/audio_file_reader.dart';
import 'package:mbsketch/features/library/domain/sessions/library_cubit.dart';
import 'package:mbsketch/core/document/domain/project.dart';
import 'package:mbsketch/features/project_files/data/project_store.dart';
import 'package:mbsketch/core/media/waveform_cubit.dart';
import 'package:mbsketch/core/platform/file_picker_memory.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_import_cubit.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_session.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_files.dart';
import 'package:mbsketch/features/video_annotation/presentation/export/video_export_cubit.dart';
import 'package:mbsketch/features/video_annotation/domain/export/use_cases/video_export_operation.dart';
import 'package:mbsketch/features/video_annotation/data/native_tracking_review_factory.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_audio_mixer.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_inspector.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_media_access.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_document_access.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_playback.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_export_publisher.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_frame_decoder.dart';
import 'package:mbsketch/features/video_annotation/data/native_video_mp4_encoder.dart';
import 'package:mbsketch/features/video_annotation/presentation/workspace/video_workspace_page.dart';
import 'package:mbsketch/features/video_annotation/presentation/library/video_library_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Bloc.observer = _ProbeObserver();
  runApp(
    MaterialApp(
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const _Launcher(),
    ),
  );
}

/// Local qualification diagnostics; no uploaded data or encoded audio payloads.
class _ProbeObserver extends BlocObserver {
  @override
  void onError(BlocBase<dynamic> bloc, Object error, StackTrace stackTrace) {
    final folder = Directory('${Directory.systemTemp.path}/video-native-probe');
    folder.createSync(recursive: true);
    File('${folder.path}/audio-import-error.txt')
        .writeAsStringSync('${bloc.runtimeType}: $error\n$stackTrace');
    super.onError(bloc, error, stackTrace);
  }
}

class _Launcher extends StatefulWidget {
  const _Launcher();
  @override
  State<_Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<_Launcher> {
  bool running = false;
  String status =
      'Open the independent workspace, import a video, select/review a target, draw and play. Return here when finished.';
  Future<void> start() async {
    if (running) return;
    setState(() => running = true);
    final contents = File(Platform.resolvedExecutable).parent.parent.path;
    final inspector = NativeVideoInspector(
      executablePath: '$contents/Helpers/video-source-inspector',
    );
    final tracking = NativeTrackingReviewFactory(
      executable: '$contents/Helpers/video-tracking-worker',
      inspector: inspector,
    );
    final importer = VideoWorkspaceImportCubit(
      access: NativeVideoMediaAccess(),
      inspector: inspector,
      createWorkspace: (document) => VideoWorkspaceSession(
        document: document,
        player: NativeVideoPlayback(),
        mixer: const NativeVideoAudioMixer(),
      ),
    );
    final report = <String, Object?>{
      'qualification': 'Interactive signed sandbox smoke; not full feature, accuracy or performance acceptance',
    };
    final files = VideoWorkspaceFiles(
      importer: importer,
      access: NativeVideoDocumentAccess(),
    );
    final picker = FilePickerMemory();
    final audioReader = AudioFileReader(WaveformRepository());
    final library = LibraryCubit(ProjectStore());
    final publisher = NativeVideoExportPublisher();
    final exporter = VideoExportCubit(
      createExport: (document, progress) => VideoExportOperation(
        document: document,
        inspector: inspector,
        decoder: NativeVideoFrameDecoder(
          executablePath: '$contents/Helpers/video-frame-reader',
        ),
        mixer: const NativeVideoAudioMixer(),
        encoder: const NativeVideoMp4Encoder(),
        onProgress: progress,
      ),
      publisher: publisher,
    );
    try {
      await library.load();
      final catalog = (jsonDecode(
        await rootBundle.loadString('assets/library/catalog.json'),
      ) as List).map((item) => Map<String, dynamic>.from(item as Map)).toList();
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => VideoWorkspacePage(
            importer: importer,
            createReview: tracking.newTarget,
            files: files,
            audioReader: audioReader,
            exporter: exporter,
            openLibrary: (context, session) async {
              await showVideoLibraryDialog(
                context,
                session: session,
                library: library,
                catalog: catalog,
                drawDuration: const Duration(seconds: 1),
                readBuiltIn: (item) async => Graphic(
                  name: item['name'] as String,
                  svg: await rootBundle.loadString(item['asset'] as String),
                ),
              );
            },
            pickAudio: () async {
              final file = await picker.pickFile(
                PickerLocation.audio,
                extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
              );
              if (file == null) return null;
              return SceneAudioFile(
                file.name,
                file.readAsBytes,
                size: await file.length(),
              );
            },
          ),
        ),
      );
      final workspace = importer.state.workspace;
      if (workspace == null) throw StateError('No workspace was imported.');
      final document = workspace.document.state.document;
      final verified = await inspector.inspect(document.source.path).result;
      report.addAll({
        'success': document.source.sameContent(verified),
        'sandbox': Platform.environment['APP_SANDBOX_CONTAINER_ID'] != null,
        'sourceFingerprint': document.source.fingerprint,
        'sourceDurationUs': document.source.duration.inMicroseconds,
        'sourceFrames': document.source.frameTimes.length,
        'sourceWidth': document.source.width,
        'sourceHeight': document.source.height,
        'originalHasAudio': document.source.hasAudio,
        'targets': [
          for (final target in document.targets)
            {
              'samples': target.path?.samples.length,
              'validSamples': target.path?.validSampleCount,
              'region': target.region.toCoordinates(),
              'viewport': target.viewport.toCoordinates(),
            },
        ],
        'annotations': document.annotations.length,
        'trackedAnnotations': document.annotations
            .where((item) => item.targetId != null)
            .length,
        'documentRevision': workspace.document.state.revision,
        'savedDocument': files.state.save?.state.path,
        'unsavedChanges': files.state.save?.hasUnsavedChanges,
        'saveFailed':
            files.state.save?.state.error != null || files.state.error != null,
        'sourceUnchangedAfterWorkflow': document.source.sameContent(verified),
        'exportPhase': exporter.state.phase.name,
        'exportPath': exporter.state.path,
        'exportError': exporter.state.error == null
            ? null
            : '${exporter.state.error}',
      });
    } catch (error, stack) {
      report.addAll({'success': false, 'error': '$error', 'stack': '$stack'});
    } finally {
      try {
        // Both owners must cancel their own picker: a file-open intent can be
        // awaiting the borrowed importer's source selection during route exit.
        try {
          await exporter.close();
        } finally {
          try {
            await publisher.close();
          } finally {
            await Future.wait([
              library.close(),
              files.close(),
              importer.close(),
            ]);
          }
        }
        report['routeReleased'] = true;
      } catch (error) {
        report.addAll({'success': false, 'closeError': '$error'});
      }
      final output = Directory(
        '${Directory.systemTemp.path}/video-native-probe',
      );
      await output.create(recursive: true);
      await File('${output.path}/validation.json')
          .writeAsString(jsonEncode(report), flush: true);
      if (mounted) {
        setState(() {
          running = false;
          status = jsonEncode(report);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SizedBox(
        width: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(status),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: running ? null : start,
              child: const Text('Open workspace probe'),
            ),
          ],
        ),
      ),
    ),
  );
}
