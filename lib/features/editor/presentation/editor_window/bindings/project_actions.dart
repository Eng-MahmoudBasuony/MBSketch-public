import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../app/di/video_hand_dependencies.dart';
import '../../../../../core/document/domain/project.dart';
import '../../../../../core/media/audio_file_reader.dart';
import '../../../../../core/platform/file_picker_memory.dart';
import '../../../../../l10n/app_strings.dart';
import '../../../../design_system/presentation/buttons/app_button.dart';
import '../../../../design_system/presentation/dialog_completion.dart';
import '../../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../../design_system/presentation/feedback/app_feedback.dart';
import '../../../../design_system/presentation/fields/app_text_field.dart';
import '../../../../design_system/presentation/typography/app_text.dart';
import '../../../../video_annotation/presentation/workspace/native_video_workspace.dart';
import '../editor_session.dart';
import 'playback_actions.dart';

final class ProjectActions {
  ProjectActions(this._window, this._playback);

  final EditorSession _window;
  final PlaybackActions _playback;

  Future<bool> mayClose() async {
    if (!_window.mounted ||
        _window.editor.isClosed ||
        _window.projectSave.state.saving) {
      return false;
    }
    final epoch = _window.editor.documentEpoch;
    bool current() =>
        _window.mounted &&
        !_window.editor.isClosed &&
        _window.editor.documentEpoch == epoch;
    if (!_window.launched || !_window.editor.dirty) return true;
    final navigator = Navigator.of(_window.context, rootNavigator: true);
    final route = DialogRoute<String>(
      context: _window.context,
      themes: InheritedTheme.capture(
        from: _window.context,
        to: navigator.context,
      ),
      builder: (ctx) => AppDialog.alert(
        title: AppText(ctx.l10n.unsavedChanges),
        content: AppText(ctx.l10n.saveProjectBeforeClosing),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.pop(ctx, 'cancel'),
            child: AppText(ctx.l10n.cancel),
          ),
          AppButton.text(
            onPressed: () => Navigator.pop(ctx, 'discard'),
            child: AppText(ctx.l10n.discard),
          ),
          AppButton.elevated(
            onPressed: () => Navigator.pop(ctx, 'save'),
            child: AppText(ctx.l10n.save),
          ),
        ],
      ),
    );
    final popped = navigator.push(route);
    // TransitionRoute.completed also settles if its Navigator is disposed,
    // unlike the popped Future alone. Keep the owner's dialog lifetime bounded.
    final result = await waitForDialogCompletion(route, popped);
    if (!current()) return false;
    if (result == 'discard') return true;
    if (result == 'save') {
      final saved = await save();
      return current() && saved && !_window.editor.dirty;
    }
    return false;
  }

  Future<void> openVideoWorkspace() async {
    if (_window.videoWorkspaceOpen || _window.exporting || !_window.ready) {
      return;
    }
    _window.updateView(() => _window.videoWorkspaceOpen = true);
    _playback.stop(resetTime: false);
    try {
      await _window.audio.pause();
      if (!_window.mounted) return;
      await openNativeVideoWorkspace(
        _window.context,
        library: _window.libraryCubit,
        catalog: _window.catalog,
        audioReader: _window.videoAudioReader,
        registerAppExit: _window.appExit.registerWorkspace,
        registerNativeCommands: _window.nativeCommandScope.register,
        importCustomHand: () => pickVideoHand(_window.pickerMemory),
        pickAudio: () async {
          final file = await _window.pickerMemory.pickFile(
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
      );
    } finally {
      if (_window.mounted) {
        _window.updateView(() => _window.videoWorkspaceOpen = false);
      }
    }
  }

  Future<void> newProject() async {
    if (!await mayClose() || !_window.mounted) return;
    final name = await textDialog('New Project', 'Untitled Project');
    if (name == null) return;
    _playback.stop();
    _window.projectSave.attach();
    _window.editor.load(DoodleProject(title: name));
    _window.updateView(() => _window.launched = true);
  }

  Future<void> openProject() async {
    if (!await mayClose()) return;
    final project = await _window.store.open(
      knownContents: _window.projectSave.state.contents,
      shareMediaFrom: _window.editor.state.project,
    );
    if (project == null) return;
    _playback.stop();
    _window.projectSave.attach(
      path: _window.store.openedPath,
      contents: _window.store.openedContents,
    );
    _window.editor.load(project);
    _window.updateView(() => _window.launched = true);
    if (_window.store.importWarnings.isNotEmpty) {
      _window.message(_window.store.importWarnings.join("\n"));
    }
  }

  Future<bool> save({bool asCopy = false}) async {
    if (!_window.mounted ||
        _window.projectSave.isClosed ||
        _window.projectSave.state.saving) {
      return false;
    }
    final epoch = _window.editor.documentEpoch;
    final session = _window.projectSave.session;
    final operation = _window.projectSave.operation + 1;
    final notice = 'project-save:$session:$operation';
    bool current() =>
        _window.mounted &&
        !_window.editor.isClosed &&
        _window.editor.documentEpoch == epoch &&
        !_window.projectSave.isClosed &&
        _window.projectSave.session == session &&
        _window.projectSave.operation == operation;
    final snapshot = _window.editor.state.project;
    final updating = _window.projectSave.state.canUpdate && !asCopy;
    try {
      _window.message(
        'Saving project…',
        kind: FeedbackKind.progress,
        id: notice,
      );
      final receipt = await _window.projectSave.saveWithReceipt(
        snapshot,
        asCopy: asCopy,
      );
      if (!current() || !_window.projectSave.isCurrent(receipt)) {
        if (_window.mounted) AppFeedback.dismiss(_window.context, notice);
        return false;
      }
      if (!receipt.saved) {
        if (_window.mounted) AppFeedback.dismiss(_window.context, notice);
        return false;
      }
      _window.editor.saved(snapshot);
      _window.message(
        updating ? 'Project updated' : 'Project saved',
        kind: FeedbackKind.success,
        id: notice,
      );
      try {
        await _window.store.remember(snapshot, path: receipt.path);
        if (!await _window.recentProjects.load() && current()) {
          _window.message(
            'Project saved, but the recent projects list could not be updated.',
          );
        }
      } catch (_) {
        if (!current()) {
          if (_window.mounted) AppFeedback.dismiss(_window.context, notice);
          return false;
        }
        _window.message(
          'Project saved, but the recent projects list could not be updated.',
        );
      }
      if (!current()) {
        if (_window.mounted) AppFeedback.dismiss(_window.context, notice);
        return false;
      }
      return true;
    } catch (e) {
      if (!current()) {
        if (_window.mounted) AppFeedback.dismiss(_window.context, notice);
        return false;
      }
      _window.message(
        e is PlatformException && e.message != null
            ? e.message!
            : e is FormatException
            ? e.message
            : 'Could not update the project. Reopen the file or save a new copy.',
        kind: FeedbackKind.error,
        id: notice,
      );
      return false;
    }
  }

  Future<String?> textDialog(String title, String initial) =>
      showDialog<String>(
        context: _window.context,
        builder: (ctx) {
          var value = initial;
          return AppDialog.alert(
            title: AppText(_window.localizeMessage(title)),
            content: AppTextField.form(
              initialValue: initial,
              autofocus: true,
              onChanged: (v) => value = v,
              onFieldSubmitted: (v) => Navigator.pop(ctx, v),
            ),
            actions: [
              AppButton.text(
                onPressed: () => Navigator.pop(ctx),
                child: AppText(ctx.l10n.cancel),
              ),
              AppButton.elevated(
                onPressed: () => Navigator.pop(ctx, value),
                child: AppText(ctx.l10n.create),
              ),
            ],
          );
        },
      );
}
