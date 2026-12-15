import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/document/domain/project.dart';
import '../domain/built_in_template_catalog.dart';
import 'flutter_demo_artwork.dart';

import 'character_template.dart';
import 'dart_lesson_template.dart';

/// Polished starter compositions for the default 960×540 board. Every visual
/// remains an ordinary editable Graphic after insertion.
class BuiltInTemplates {
  static const flutterDash = BuiltInTemplateCatalog.flutterDash;
  static const dartAsyncGenerators = BuiltInTemplateCatalog.dartAsyncGenerators;
  static const names = BuiltInTemplateCatalog.names;

  static Future<Scene> load(String name) async {
    if (!names.contains(name)) throw ArgumentError.value(name, 'name');
    if (name == flutterDash) return createFlutterDashScene();
    final isDartLesson = name == dartAsyncGenerators;
    final characters = isDartLesson
        ? const <String>[]
        : await Future.wait([
            for (final file in ['peep-102.svg', 'peep-64.svg', 'peep-43.svg'])
              rootBundle.loadString('assets/library/$file'),
          ]);

    final narration = switch (name) {
      dartAsyncGenerators => await rootBundle.load(
        'assets/sounds/dart-async-generators-narration.m4a',
      ),
      _ => null,
    };
    final narrationName = switch (name) {
      dartAsyncGenerators => 'dart-async-generators-narration.m4a',
      _ => null,
    };

    return Scene(
      name: name,
      voiceover: narration == null
          ? null
          : AudioClip(
              name: narrationName!,
              data: base64Encode(
                narration.buffer.asUint8List(
                  narration.offsetInBytes,
                  narration.lengthInBytes,
                ),
              ),
              volume: 1,
            ),
      cameras: isDartLesson
          ? [
              CameraMove(
                start: 0,
                end: 12.5,
                fromX: 480,
                fromY: 270,
                fromZoom: 1,
                toZoom: 1.025,
                toX: 480,
                toY: 270,
                ease: CameraEase.easeInOut,
              ),
              CameraMove(
                start: 12.5,
                end: 30,
                fromX: 480,
                fromY: 270,
                toX: 480,
                toY: 270,
                fromZoom: 1.025,
                toZoom: 1.015,
                ease: CameraEase.easeInOut,
              ),
              CameraMove(
                start: 35.8,
                end: 56,
                toX: 480,
                toY: 270,
                fromX: 480,
                fromY: 270,
                fromZoom: 1.015,
                toZoom: 1.025,
                ease: CameraEase.easeInOut,
              ),
              CameraMove(
                start: 57,
                end: 64.8,
                fromX: 480,
                fromY: 270,
                toX: 480,
                toY: 270,
                fromZoom: 1.025,
                toZoom: 1,
                ease: CameraEase.easeInOut,
              ),
            ]
          : const [],
      graphics: isDartLesson
          ? dartLessonGraphics()
          : characterGraphics(name, characters),
    );
  }

  /// Optional project-level writing ambience for templates designed with
  /// sound. Existing project music must remain untouched by the caller.
  static Future<AudioClip?> suggestedMusic(String name) async {
    if (name != dartAsyncGenerators) return null;
    final bytes = await rootBundle.load('assets/sounds/writing_pencil.wav');
    return AudioClip(
      name: 'writing_pencil.wav',
      data: base64Encode(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      ),
      volume: .22,
      drawingOnly: true,
    );
  }

  static DoodleProject applySuggestedMusic(
    DoodleProject project,
    AudioClip? suggested,
  ) {
    if (suggested == null) return project;
    final current = project.music;
    final legacyFlutterAmbience =
        current?.name == 'writing_soft.wav' &&
        current?.drawingOnly == true &&
        ((current?.volume ?? 0) - .14).abs() < 1e-9;
    if (current != null && !legacyFlutterAmbience) return project;
    return project.copyWith(music: suggested);
  }
}
