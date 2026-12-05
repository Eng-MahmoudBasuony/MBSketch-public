import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/media/application/audio_file_reader.dart';
import '../../../../core/document/domain/project.dart' show SceneAudioClip;
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import '../../../scene_audio/presentation/audio_editor/widgets/audio_trim_editor.dart';
import '../../../scene_audio/presentation/audio_editor/widgets/audio_volume_control.dart';
import 'video_audio_draft_cubit.dart';
import 'video_narration_leveling.dart';
import '../../../audio_leveling/presentation/audio_leveling/audio_leveling_dialog.dart';
import '../../application/video_document_cubit.dart';
import '../../../design_system/presentation/buttons/app_button.dart';
import '../../../design_system/presentation/buttons/app_icon_button.dart';
import '../../../design_system/presentation/dialogs/app_dialog.dart';
import '../../../design_system/presentation/feedback/app_progress_indicator.dart';
import '../../../design_system/presentation/typography/app_text.dart';

Future<void> showVideoAudioDialog(
  BuildContext context, {
  required VideoDocumentCubit owner,
  required AudioFileReader reader,
  required Future<SceneAudioFile?> Function() pickAudio,
  required Duration insertionTime,
}) async {
  final draft = VideoAudioDraftCubit(owner: owner, reader: reader);
  try {
    await showDialog<void>(
      context: context,
      builder: (_) => _VideoAudioDialog(
        draft: draft,
        pickAudio: pickAudio,
        insertionTime: insertionTime,
      ),
    );
  } finally {
    await draft.close();
  }
}

class _VideoAudioDialog extends StatefulWidget {
  const _VideoAudioDialog({
    required this.draft,
    required this.pickAudio,
    required this.insertionTime,
  });
  final VideoAudioDraftCubit draft;
  final Future<SceneAudioFile?> Function() pickAudio;
  final Duration insertionTime;
  @override
  State<_VideoAudioDialog> createState() => _VideoAudioDialogState();
}

class _VideoAudioDialogState extends State<_VideoAudioDialog> {
  String? editing, localError;
  bool picking = false;
  final invalid = <String>{};
  double seconds(Duration time) =>
      time.inMicroseconds / Duration.microsecondsPerSecond;

  void intent(VoidCallback action) {
    try {
      action();
    } on StateError {
      setState(
        () => localError = 'The video or audio changed. Reopen audio editing.',
      );
    }
  }

  Future<void> add() async {
    if (picking || widget.draft.state.busy) return;
    setState(() {
      picking = true;
      localError = null;
    });
    try {
      final file = await widget.pickAudio();
      if (!mounted || file == null) return;
      await widget.draft.importAudio(file, widget.insertionTime);
    } on StateError {
      if (mounted) {
        setState(
          () =>
              localError = 'The video or audio changed. Reopen audio editing.',
        );
      }
    } catch (_) {
      if (mounted) setState(() => localError = 'Unable to import audio.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> level() async {
    if (picking || widget.draft.state.busy) return;
    await showNarrationLeveling(
      context,
      document: VideoNarrationLevelingDocument(widget.draft),
      description:
          context.l10n.matchAddedNarrationTargetLevelReferenceRecording,
      waveforms: widget.draft.reader.waveforms,
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<VideoAudioDraftCubit, VideoAudioDraftState>(
    bloc: widget.draft,
    builder: (context, state) {
      final selected = state.audio
          .where((item) => item.id == editing)
          .firstOrNull;
      final busy = picking || state.busy;
      if (selected != null) {
        return AppDialog.alert(
          title: AppText(context.l10n.editAudio),
          content: SizedBox(
            width: 640,
            height: MediaQuery.sizeOf(context).height * .65,
            child: AudioTrimEditor(
              key: ValueKey(selected.id),
              source: SceneAudioClip(
                id: selected.id,
                clip: selected.clip,
                start: seconds(selected.start),
                sourceDuration: seconds(selected.sourceDuration),
              ),
              waveforms: widget.draft.reader.waveforms,
              onCancel: () => setState(() => editing = null),
              onSave: (clip) {
                intent(
                  () => widget.draft.edit(selected.id, clip, selected.start),
                );
                setState(() => editing = null);
              },
            ),
          ),
        );
      }
      final error = localError ?? state.error;
      return AppDialog.alert(
        title: AppText(context.l10n.videoAudio),
        content: SizedBox(
          width: 640,
          height: MediaQuery.sizeOf(context).height * .6,
          child: ListView(
            children: [
              AppText(context.l10n.originalVideoAudio),
              AudioVolumeControl(
                volume: state.originalVolume,
                onChanged: busy || !widget.draft.original.source.hasAudio
                    ? null
                    : (value) => intent(() => widget.draft.volume(value)),
              ),
              if (!widget.draft.original.source.hasAudio)
                AppText(context.l10n.videoHasNoOriginalAudio),
              const Divider(),
              AppButton.tonalIcon(
                onPressed: busy ? null : add,
                icon: const Icon(Icons.audio_file_outlined),
                label: AppText(context.l10n.addAudio),
              ),
              if (supportsLoudnessLeveling)
                AppButton.secondaryIcon(
                  onPressed: busy || state.audio.isEmpty ? null : level,
                  icon: const Icon(Icons.equalizer),
                  label: AppText(context.l10n.unifyNarrationLoudness),
                ),
              if (busy) const AppLinearProgressIndicator(),
              for (final audio in state.audio)
                Card(
                  key: ValueKey(audio.id),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: AppText(audio.clip.name)),
                            AppIconButton(
                              tooltip: context.l10n.editAudio,
                              onPressed: busy
                                  ? null
                                  : () => setState(() => editing = audio.id),
                              icon: const Icon(Icons.content_cut),
                            ),
                            AppIconButton(
                              tooltip: context.l10n.removeAudio,
                              onPressed: busy
                                  ? null
                                  : () {
                                      intent(
                                        () => widget.draft.remove(audio.id),
                                      );
                                      invalid.remove(audio.id);
                                    },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                        NumericField(
                          label: context.l10n.audioPositionSeconds,
                          enabled: !busy,
                          value: seconds(audio.start),
                          validator: (text) {
                            final value = double.tryParse(text ?? '');
                            return value != null &&
                                    value.isFinite &&
                                    value >= 0 &&
                                    value <=
                                        seconds(
                                          widget.draft.original.source.duration,
                                        )
                                ? null
                                : context.l10n.audioPositionMustWithinVideo;
                          },
                          onValidityChanged: (valid) => setState(() {
                            if (valid) {
                              invalid.remove(audio.id);
                            } else {
                              invalid.add(audio.id);
                            }
                          }),
                          onChanged: (value) => intent(
                            () => widget.draft.position(
                              audio.id,
                              Duration(
                                microseconds:
                                    (value * Duration.microsecondsPerSecond)
                                        .round(),
                              ),
                            ),
                          ),
                        ),
                        AudioVolumeControl(
                          volume: audio.clip.volume,
                          onChanged: busy
                              ? null
                              : (value) => intent(
                                  () =>
                                      widget.draft.clipVolume(audio.id, value),
                                ),
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: audio.clip.drawingOnly,
                          title: AppText(context.l10n.playOnlyWhilePenDraws),
                          subtitle: AppText(
                            context
                                .l10n
                                .silencesClipAfterDrawingCompletesWhenTrackingLost,
                          ),
                          onChanged: busy
                              ? null
                              : (value) => intent(
                                  () => widget.draft.clipDrawingOnly(
                                    audio.id,
                                    value ?? false,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (error != null)
                AppText(
                  context.localizeMessage(error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          AppButton.text(
            onPressed: () => Navigator.of(context).pop(),
            child: AppText(context.l10n.cancel),
          ),
          AppButton.primary(
            onPressed: busy || error != null || invalid.isNotEmpty
                ? null
                : () => intent(() {
                    widget.draft.apply();
                    Navigator.of(context).pop();
                  }),
            child: AppText(context.l10n.apply),
          ),
        ],
      );
    },
  );
}
