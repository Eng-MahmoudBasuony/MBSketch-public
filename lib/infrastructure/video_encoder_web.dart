import '../domain/mp4_encoding.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import '../engine/audio_timeline.dart';
import '../engine/timeline.dart';
import 'export_cancellation.dart';
import '../features/export_session/domain/export_artifact.dart';
import '../engine/export_timeline.dart';

@JS('doodleEncoderBegin')
external JSPromise<JSAny?> _begin(JSString json);
@JS('doodleEncoderFrame')
external JSPromise<JSAny?> _frame(JSUint8Array bytes, JSNumber index);
@JS('doodleEncoderFinish')
external JSPromise<JSUint8Array> _finish();
@JS('doodleEncoderAbort')
external JSPromise<JSAny?> _abort();
bool get supportsMp4 => true;
Future<Uint8List> encodeMp4(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
  Mp4Encoding? encoding,
}) async {
  if (plan.project.settings.isTransparent) {
    throw UnsupportedError(
      'MP4 does not preserve transparency. Choose PNG frames or use the desktop app for ProRes MOV.',
    );
  }
  final regions = resolveAudioRegions(plan, forExport: true);
  final settings = {
    if (encoding != null)
      'encodingArguments': encoding.videoArguments(
        plan.project.settings.videoRate.fps,
      ),
    if (encoding != null) 'audioKbps': encoding.audioKbps,
    'width': plan.project.settings.outputSize.width.round(),
    'height': plan.project.settings.outputSize.height.round(),
    'fps': plan.project.settings.videoRate.ffmpeg,
    'sampleRate': plan.project.settings.audioSampleRate,
    'channels': plan.project.settings.audioChannels,
    'duration':
        exportSamples(plan).length / plan.project.settings.videoRate.fps,
    'audio': [
      for (final region in regions)
        {'data': region.clip.data, 'extension': 'bin'},
    ],
    'audioFilter': regions.isEmpty ? null : audioMixFilter(regions),
  };
  cancellation?.check();
  final removeCancellation = cancellation?.listen(
    () => unawaited(
      _abort().toDart.catchError((_) {
        return null;
      }),
    ),
  );
  try {
    await _begin(jsonEncode(settings).toJS).toDart;
    var i = 0;
    await for (final bytes in frames) {
      await _frame(bytes.toJS, (i++).toJS).toDart;
    }
    final result = await _finish().toDart;
    cancellation?.check();
    return Uint8List.fromList(result.toDart);
  } catch (_) {
    cancellation?.check();
    rethrow;
  } finally {
    removeCancellation?.call();
    await _abort().toDart;
  }
}

bool get supportsProRes => false;
Future<Uint8List> encodeProRes(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
}) async {
  throw UnsupportedError(
    'ProRes MOV is available in the desktop/mobile app. Use transparent PNG frames here.',
  );
}

Future<ExportArtifact> encodeMp4Artifact(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
  Mp4Encoding? encoding,
}) async => MemoryExportArtifact(
  await encodeMp4(
    plan,
    frames,
    progress,
    cancellation: cancellation,
    encoding: encoding,
  ),
);

Future<ExportArtifact> encodeProResArtifact(
  ProjectPlan plan,
  Stream<Uint8List> frames,
  void Function(double) progress, {
  ExportCancellation? cancellation,
}) async => MemoryExportArtifact(
  await encodeProRes(plan, frames, progress, cancellation: cancellation),
);
