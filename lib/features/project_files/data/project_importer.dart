import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;

import '../../../core/document/domain/project_json_decode.dart';

import '../../../core/document/domain/project.dart';
import 'project_decode.dart';

class ProjectImportResult {
  const ProjectImportResult(this.project, this.warnings);
  final DoodleProject project;
  final List<String> warnings;
}

DoodleProject _decodeSharingMedia((String, DoodleProject) input) =>
    DoodleProject.fromJson(
      decodeProjectJson(
        input.$1,
        sharedValues: projectSharedStrings(input.$2.toJson()),
      ) as Map<String, dynamic>,
    );

Future<ProjectImportResult> importProject(
  String json,
  Future<Uint8List?> Function(String) read, {
  DoodleProject? shareMediaFrom,
}) async {
  // Borrow only equal immutable payloads; fresh JSON and linked assets are
  // still decoded/read. Collection or document identity never transfers.
  var project = shareMediaFrom != null && json.length > projectDecodeInlineLimit
      ? await compute(_decodeSharingMedia, (
          json,
          shareMediaFrom,
        ), debugLabel: 'project-file-import-shared-media')
      : await decodeProjectInput(
          json,
          DoodleProject.decode,
          debugLabel: 'project-file-import',
        );
  final warnings = <String>[];
  Future<String?> asset(dynamic path) async {
    if (path is! String || path.isEmpty) return null;
    final bytes = await read(path);
    if (bytes == null) {
      warnings.add(
        'Missing linked file: $path. Relink it in Project or Scene Settings.',
      );
      return null;
    }
    return base64Encode(bytes);
  }

  Future<AudioClip?> audio(
    Map<String, dynamic> j,
    String prefix, {
    bool music = false,
  }) async {
    final path = j['${prefix}Path'];
    final data = await asset(path);
    return data == null
        ? null
        : AudioClip(
            name: (path as String).replaceAll('\\', '/').split('/').last,
            data: data,
            trimStart: number(j['${prefix}TrimStart']),
            trimEnd: number(j['${prefix}TrimEnd']),
            volume: music ? number(j['AudioVolume'], 100) / 100 : 1,
          );
  }

  if (project.music == null) {
    final clip = await audio(project.sourceJson, 'Audio', music: true);
    if (clip != null) project = project.copyWith(music: clip);
  }
  final scenes = <Scene>[];
  for (final scene in project.scenes) {
    final clip = scene.voiceover ?? await audio(scene.sourceJson, 'Voiceover');
    scenes.add(clip == null ? scene : scene.copyWith(voiceover: clip));
  }
  project = project.copyWith(scenes: scenes);
  if (project.settings.customHand == null) {
    final data = await asset(
      project.settings.sourceJson['CustomHandImagePath'],
    );
    if (data != null) {
      project = project.copyWith(
        settings: project.settings.copyWith(customHand: data),
      );
    }
  }
  return ProjectImportResult(project, List.unmodifiable(warnings));
}
