import 'dart:developer' as developer;
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../../core/media/export_service.dart';
import '../../../../core/rendering/renderer.dart';
import '../../../../core/rendering/timeline.dart';

/// An app-owned, unique destination. The caller cannot supply filesystem paths.
Future<Map<String, String>> deliverVideo(
  ExportService service,
  ProjectPlan plan,
  DoodleRenderer renderer,
  void Function(double) progress, {
  required void Function() onCommitted,
}) async {
  final artifact = await service.artifact(
    plan,
    renderer,
    progress,
    format: 'mp4',
  );
  Directory? folder;
  var complete = false;
  try {
    service.cancellation.check();
    final root = await getApplicationDocumentsDirectory();
    folder = await root.createTemp('MBSketch-');
    final video = File('${folder.path}/video.mp4');
    final project = File('${folder.path}/project.mbsketch');
    final script = File('${folder.path}/script.txt');
    await File(artifact.filePath!).copy(video.path);
    await project.writeAsString(plan.project.encode());
    await script.writeAsString(
      plan.project.scenes
          .map((scene) {
            final lines = scene.sourceJson['MBSketchScriptV1'] as List;
            return lines.join('\n');
          })
          .join('\n\n'),
    );
    progress(1);
    service.cancellation.check();
    complete = true;
    onCommitted();
    return {
      'video': video.path,
      'project': project.path,
      'script': script.path,
    };
  } finally {
    try {
      if (!complete && folder != null) await folder.delete(recursive: true);
    } finally {
      try {
        await artifact.dispose();
      } on FileSystemException {
        if (!complete) rethrow;
        try {
          await artifact.dispose();
        } on FileSystemException {
          developer.log(
            'Could not remove temporary export files.',
            name: 'MBSketch',
          );
        }
      }
    }
  }
}
