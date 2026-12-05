import 'dart:convert';

import '../../../core/document/domain/project.dart';

enum ProjectSettingsSection { video, drawing, audio, brand }

enum SettingsIssue { dimensions, timecode, transparency }

/// Input strings remain draft data: invalid text never overwrites valid settings.
class ProjectSettingsDraft {
  ProjectSettingsDraft({
    required this.title,
    required this.settings,
    this.music,
    String? width,
    String? height,
    String? timecode,
    this.section = ProjectSettingsSection.video,
    this.error,
  }) : width = width ?? '${settings.outputSize.width.round()}',
       height = height ?? '${settings.outputSize.height.round()}',
       timecode = timecode ?? settings.startTimecode,
       matchingPresetIndex = VideoPreset.all.indexWhere(
         (preset) =>
             preset.width == settings.outputSize.width &&
             preset.height == settings.outputSize.height,
       ),
       quickBackgrounds = _quickBackgrounds(settings.boardBackground);
  final String title, width, height, timecode;
  final ProjectSettings settings;
  final AudioClip? music;
  final ProjectSettingsSection section;
  final String? error;
  final int matchingPresetIndex;
  final List<BoardBackground> quickBackgrounds;

  static List<BoardBackground> _quickBackgrounds(BoardBackground selected) {
    final backgrounds = [
      BoardBackground.board,
      BoardBackground.cream,
      BoardBackground.black,
      BoardBackground.transparent,
    ];
    if (!backgrounds.contains(selected)) backgrounds[1] = selected;
    return List.unmodifiable(backgrounds);
  }

  ProjectSettingsDraft copyWith({
    String? title,
    ProjectSettings? settings,
    String? width,
    String? height,
    String? timecode,
    ProjectSettingsSection? section,
    AudioClip? music,
    bool clearMusic = false,
    String? error,
  }) => ProjectSettingsDraft(
    title: title ?? this.title,
    settings: settings ?? this.settings,
    width: width ?? this.width,
    height: height ?? this.height,
    timecode: timecode ?? this.timecode,
    section: section ?? this.section,
    music: clearMusic ? null : music ?? this.music,
    error: error,
  );
  SettingsIssue? get issue {
    if (!validVideoDimensions(int.tryParse(width), int.tryParse(height))) {
      return SettingsIssue.dimensions;
    }
    if (!validTimecode(timecode, settings.videoRate)) {
      return SettingsIssue.timecode;
    }
    if (settings.isTransparent && !settings.movCodec.supportsAlpha) {
      return SettingsIssue.transparency;
    }
    return null;
  }
}

bool sameProjectSettings(ProjectSettings a, ProjectSettings b) =>
    identical(a, b) || jsonEncode(a.toJson()) == jsonEncode(b.toJson());

/// Rebase unrelated scene edits; reject replacement documents or concurrently
/// changed fields owned by this draft. Unknown saved settings remain intact.
DoodleProject? mergeProjectSettingsDraft(
  DoodleProject source,
  DoodleProject current,
  ProjectSettingsDraft draft,
) {
  if (source.id != current.id ||
      current.title != source.title ||
      !sameProjectSettings(current.settings, source.settings) ||
      !identical(source.music, current.music) ||
      draft.issue != null) {
    return null;
  }
  if (current.title == draft.title &&
      sameProjectSettings(current.settings, draft.settings) &&
      identical(current.music, draft.music)) {
    return current;
  }
  return current.copyWith(
    title: draft.title,
    settings: draft.settings,
    music: draft.music,
    clearMusic: draft.music == null && current.music != null,
  );
}

/// Three generic canvas orientations use the existing output presets, not
/// platform-dependent new defaults or changes to artwork coordinates.
enum CanvasFormat {
  landscape,
  portrait,
  square;

  VideoPreset get preset {
    final size = ProjectSettings(aspect: index).outputSize;
    return VideoPreset.all.firstWhere(
      (p) => p.width == size.width && p.height == size.height,
    );
  }

  String get label => switch (this) {
    landscape => 'Landscape',
    portrait => 'Portrait',
    square => 'Square',
  };
  String get ratio => switch (this) {
    landscape => '16:9',
    portrait => '9:16',
    square => '1:1',
  };
  double get aspectRatio => preset.width / preset.height;
  bool matches(ProjectSettings settings) =>
      (settings.outputSize.aspectRatio - aspectRatio).abs() < .001;
}
