import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/director_media_dependencies.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_profiles/presentation/profiles/widgets/design_profile_picker.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/fields/app_text_field.dart';
import '../../../design_system/presentation/images/app_image.dart';
import '../../../design_system/presentation/typography/app_selectable_text.dart';
import '../../../design_system/presentation/typography/app_text.dart';
import '../../../editor/domain/document/editor_cubit.dart';
import '../../../script_studio/domain/sessions/studio_cubit.dart';
import '../../domain/director_protocol.dart';
import '../../domain/director_reference.dart';
import 'director_cubit.dart';
import 'widgets/director_account_bar.dart';
import 'widgets/director_composer_actions.dart';
import 'widgets/director_conversation.dart';
import 'widgets/director_preview.dart';
import 'widgets/director_project_audio_dialog.dart';
import 'widgets/director_scope_controls.dart';

export 'widgets/director_project_audio_dialog.dart'
    show directorAudioPickerWidth;

part 'widgets/director_recording_summary.dart';
part 'widgets/director_reference_chips.dart';
part 'widgets/director_composer_status.dart';
part 'widgets/director_dialog_header.dart';

/// Composition owns the dedicated conversation resources. The editor, artwork
/// store and native action callbacks remain borrowed and are never disposed here.
class VideoDirectorDialog extends StatefulWidget {
  const VideoDirectorDialog({
    super.key,
    required this.director,
    required this.studio,
    required this.editor,
    required this.picker,
    required this.audio,
  });
  final DirectorCubit director;
  final StudioCubit studio;
  final EditorCubit editor;
  final FilePickerMemory picker;
  final AudioPlayback audio;
  @override
  State<VideoDirectorDialog> createState() => _VideoDirectorDialogState();
}

class _VideoDirectorDialogState extends State<VideoDirectorDialog> {
  final input = TextEditingController();
  bool _pausing = false;
  bool _pauseFailed = false;

  // Bind to the current picker even if the parent replaces it on rebuild.
  DirectorMediaInputs get _media => directorMediaInputs(widget.picker);
  @override
  void initState() {
    super.initState();
    if (!widget.studio.state.loaded) unawaited(widget.studio.load());
    unawaited(widget.director.load());
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _attach() =>
      widget.director.importRecording(_media.recording, isOpen: () => mounted);

  Future<void> _projectAudio() async {
    await widget.director.loadProjectAudio();
    if (!mounted || widget.director.state.error.isNotEmpty) return;
    final use = await showDialog<bool>(
      context: context,
      builder: (_) => DirectorProjectAudioDialog(director: widget.director),
    );
    if (use == true && mounted) await widget.director.attachProjectAudio();
  }

  // Both actions share the same audio device. Reserve it synchronously, before
  // the DirectorCubit can mark a turn busy and before the next button rebuild.
  Future<void> _submit(DirectorSubmission action) async {
    if (!mounted || _pausing) return;
    final owner = widget;
    final route = ModalRoute.of(context);
    final director = owner.director;
    final studio = owner.studio;
    final draft = input.text;
    final state = director.state;
    final project = owner.editor.state.project;
    if (action == DirectorSubmission.message && draft.trim().isEmpty) return;
    if (!action.canStart(state, studio.state)) return;

    bool stillOpen() =>
        mounted &&
        identical(widget.director, director) &&
        identical(widget.studio, studio) &&
        identical(widget.editor, owner.editor) &&
        identical(widget.audio, owner.audio) &&
        !director.isClosed &&
        !studio.isClosed &&
        !owner.editor.isClosed &&
        route?.isCurrent != false;

    setState(() {
      _pausing = true;
      _pauseFailed = false;
    });
    try {
      await owner.audio.pause();
    } catch (_) {
      if (stillOpen()) _pauseFailed = true;
      return;
    } finally {
      if (mounted) setState(() => _pausing = false);
    }
    if (!mounted ||
        !stillOpen() ||
        !identical(owner.editor.state.project, project) ||
        !identical(director.state, state) ||
        !action.canStart(director.state, studio.state) ||
        draft != input.text) {
      return;
    }

    if (action == DirectorSubmission.automatic) {
      final request = context
          .l10n
          .automaticallyDirectSelectedAudioBackUpOriginalRebuildSceneTimingConnectedReference;
      await director.directFromAudio('$request\n$draft', draft);
      return;
    }
    // send validates and enters busy synchronously. A rejected draft stays put.
    final turn = director.send(draft);
    if (director.state.busy && input.text == draft) input.clear();
    await turn;
  }

  Future<void> _attachImage(DirectorImageRole role) =>
      widget.director.importImage(role, _media.image, isOpen: () => mounted);

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DirectorCubit, DirectorState>(
        bloc: widget.director,
        builder: (_, state) => PopScope(
          canPop: !state.busy,
          child: AppDialog.fullscreen(
            child: SafeArea(
              child: Column(
                children: [
                  _DirectorDialogHeader(
                    busy: state.busy,
                    onStop: widget.director.stop,
                  ),
                  DirectorAccountBar(
                    director: widget.director,
                    state: state,
                    studioCubit: widget.studio,
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        if (constraints.maxWidth < directorWideLayout) {
                          return _chat(state, inlinePreview: true);
                        }
                        return Row(
                          children: [
                            Expanded(child: _preview()),
                            const VerticalDivider(width: 1),
                            Expanded(child: _chat(state)),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _preview() =>
      DirectorPreview(editor: widget.editor, audio: widget.audio);

  Widget _chat(DirectorState state, {bool inlinePreview = false}) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DirectorScopeControls(director: widget.director, state: state),
        if (inlinePreview)
          ExpansionTile(
            title: AppText(context.l10n.videoPreview),
            children: [
              SizedBox(height: directorCompactPreviewHeight, child: _preview()),
            ],
          ),
        Expanded(
          child: LayoutBuilder(
            builder: (_, bodyConstraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: DirectorConversation(state: state)),
                // A profile and an expanded transcript must not push the composer off
                // short/narrow windows. Keep conversation and controls independently
                // scrollable without moving their text controllers or preview state.
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight:
                        bodyConstraints.maxHeight *
                        directorComposerHeightFraction,
                  ),
                  child: SingleChildScrollView(
                    key: const ValueKey('director-composer-scroll'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (state.recordingName.isNotEmpty)
                          _DirectorRecordingSummary(
                            state,
                            widget.director.removeRecording,
                          ),
                        if (widget.director.supportsDesignProfiles)
                          DesignProfilePicker(
                            key: const ValueKey('director-design-profile'),
                            profile: state.session.profile,
                            design:
                                state.session.profile?.design ??
                                widget.studio.state.document.design,
                            enabled: !_pausing && state.canSubmit,
                            onClear: () => widget.director.setProfile(null),
                            onSelect: (choose) async {
                              final snapshot = widget.director.state.session;
                              final profile = await choose();
                              if (!mounted ||
                                  profile == null ||
                                  widget.director.state.session != snapshot) {
                                return;
                              }
                              await widget.director.setProfile(profile);
                            },
                          ),
                        if (state.references.isNotEmpty)
                          _DirectorReferenceChips(
                            state,
                            widget.director.removeImage,
                          ),
                        _DirectorComposerStatus(
                          state,
                          pauseFailed: _pauseFailed,
                        ),
                        const SizedBox(height: 8),
                        AppTextField(
                          key: const ValueKey('director-input'),
                          controller: input,
                          enabled: !_pausing && state.canSubmit,
                          minLines: 2,
                          maxLines: 5,
                          maxLength: directorMaxInput,
                          decoration: InputDecoration(
                            border: const OutlineInputBorder(),
                            labelText: context.l10n.messageVideoScript,
                          ),
                        ),
                        DirectorComposerActions(
                          director: widget.director,
                          state: state,
                          studioCubit: widget.studio,
                          attachImage: _attachImage,
                          attach: _attach,
                          projectAudio: _projectAudio,
                          pausing: _pausing,
                          automatic: () =>
                              _submit(DirectorSubmission.automatic),
                          send: () => _submit(DirectorSubmission.message),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

// Leave at least two fifths of the remaining body for conversation. Measuring
// the bounded composer as a non-flex child keeps it anchored at the bottom even
// when its contents are shorter than this limit.
const directorComposerHeightFraction = 3 / 5;
const directorWideLayout = 900.0;
// Fits source names and a scene time range; narrow dialogs use Flutter's constraints.
const directorCompactPreviewHeight = 280.0;
const directorReferenceThumbnail = 32.0;
