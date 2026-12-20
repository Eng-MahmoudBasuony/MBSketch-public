import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/document/domain/project.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../hand_settings/data/custom_hand_calibration.dart';
import '../../domain/project_settings_draft.dart';

/// Borrows the document controller; owns only a temporary immutable session.
/// The editor owns committed changes, planning, persistence and Undo/Redo.
class ProjectSettingsCubit extends Cubit<ProjectSettingsDraft> {
  ProjectSettingsCubit(this.editor)
    : source = editor.state.project,
      epoch = editor.documentEpoch,
      super(
        ProjectSettingsDraft(
          title: editor.state.project.title,
          settings: editor.state.project.settings,
          music: editor.state.project.music,
        ),
      );
  final EditorCubit editor;
  final DoodleProject source;
  final int epoch;
  bool _selectingCustomHand = false;

  /// Selection is lazy so duplicate actions cannot start a second file picker.
  /// The file remains a draft until the existing settings commit is accepted.
  Future<void> importCustomHand(Future<Uint8List?> Function() select) async {
    if (_selectingCustomHand ||
        isClosed ||
        editor.isClosed ||
        epoch != editor.documentEpoch) {
      return;
    }
    _selectingCustomHand = true;
    final original = state.settings;
    try {
      final bytes = await select();
      if (bytes == null || isClosed) return;
      final placement = await CustomHandCalibration.detect(bytes);
      if (isClosed ||
          editor.isClosed ||
          epoch != editor.documentEpoch ||
          state.settings.customHand != original.customHand ||
          state.settings.customHandPlacement != original.customHandPlacement) {
        return;
      }
      settings(
        state.settings.copyWith(
          customHand: base64Encode(bytes),
          customHandPlacement: placement,
        ),
      );
    } finally {
      _selectingCustomHand = false;
    }
  }

  void select(ProjectSettingsSection section) =>
      emit(state.copyWith(section: section));
  void title(String value) => emit(state.copyWith(title: value));
  void settings(ProjectSettings value) => emit(state.copyWith(settings: value));
  void dimensions({String? width, String? height}) {
    var next = state.copyWith(width: width, height: height);
    final w = int.tryParse(next.width), h = int.tryParse(next.height);
    if (validVideoDimensions(w, h)) {
      if (w == source.settings.outputSize.width &&
          h == source.settings.outputSize.height &&
          source.settings.videoWidth == null &&
          source.settings.videoHeight == null) {
        next = next.copyWith(
          settings: next.settings.copyWith(aspect: source.settings.aspect),
        );
      } else if (w != next.settings.outputSize.width ||
          h != next.settings.outputSize.height) {
        next = next.copyWith(
          settings: next.settings.copyWith(videoWidth: w, videoHeight: h),
        );
      }
    }
    emit(next);
  }

  void swapDimensions() => dimensions(width: state.height, height: state.width);
  void preset(VideoPreset value) =>
      dimensions(width: '${value.width}', height: '${value.height}');
  void timecode(String value) => emit(
    state.copyWith(
      timecode: value,
      settings: validTimecode(value, state.settings.videoRate)
          ? state.settings.copyWith(startTimecode: value)
          : state.settings,
    ),
  );
  void music(AudioClip? value) =>
      emit(state.copyWith(music: value, clearMusic: value == null));
  void restoreDefaults() {
    // Preserve compatibility fields and approved embedded custom artwork.
    final defaults = ProjectSettings(
      sourceJson: source.settings.sourceJson,
      customHand: source.settings.customHand,
    );
    emit(
      ProjectSettingsDraft(
        title: state.title,
        settings: defaults,
        music: state.music,
        section: state.section,
      ),
    );
  }

  bool apply() {
    if (state.issue != null) {
      emit(
        state.copyWith(
          section: state.issue == SettingsIssue.dimensions
              ? ProjectSettingsSection.video
              : ProjectSettingsSection.audio,
          error: switch (state.issue!) {
            SettingsIssue.dimensions => 'Even dimensions: 64–8192; max 33.5 MP',
            SettingsIssue.timecode =>
              'Use HH:MM:SS:FF within the selected rate',
            SettingsIssue.transparency =>
              'Choose ProRes 4444 or 4444 XQ for transparency.',
          },
        ),
      );
      return false;
    }
    final merged = editor.isClosed || epoch != editor.documentEpoch
        ? null
        : mergeProjectSettingsDraft(source, editor.state.project, state);
    if (merged == null) {
      emit(
        state.copyWith(
          error: 'Project settings changed. Reopen this dialog to review the latest values.',
        ),
      );
      return false;
    }
    if (!identical(merged, editor.state.project)) editor.change(merged);
    return true;
  }
}
