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
          'Match added narration to a target level or a reference recording.',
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
        return AlertDialog(
          title: const LText('Edit audio'),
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
      return AlertDialog(
        title: const LText('Video audio'),
        content: SizedBox(
          width: 640,
          height: MediaQuery.sizeOf(context).height * .6,
          child: ListView(
            children: [
              const LText('Original video audio'),
              AudioVolumeControl(
                volume: state.originalVolume,
                onChanged: busy || !widget.draft.original.source.hasAudio
                    ? null
                    : (value) => intent(() => widget.draft.volume(value)),
              ),
              if (!widget.draft.original.source.hasAudio)
                const LText('This video has no original audio.'),
              const Divider(),
              FilledButton.tonalIcon(
                onPressed: busy ? null : add,
                icon: const Icon(Icons.audio_file_outlined),
                label: const LText('Add audio'),
              ),
              if (supportsLoudnessLeveling)
                OutlinedButton.icon(
                  onPressed: busy || state.audio.isEmpty ? null : level,
                  icon: const Icon(Icons.equalizer),
                  label: const LText('Unify narration loudness'),
                ),
              if (busy) const LinearProgressIndicator(),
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
                            Expanded(child: Text(audio.clip.name)),
                            IconButton(
                              tooltip: context.tr('Edit audio'),
                              onPressed: busy
                                  ? null
                                  : () => setState(() => editing = audio.id),
                              icon: const Icon(Icons.content_cut),
                            ),
                            IconButton(
                              tooltip: context.tr('Remove audio'),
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
                          label: 'Audio position (seconds)',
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
                                : context.tr(
                                    'Audio position must be within the video.',
                                  );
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
                          title: const LText('Play only while the pen draws'),
                          subtitle: const LText(
                            'Silences this clip after drawing completes or when tracking is lost.',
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
                Text(
                  context.tr(error),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const LText('Cancel'),
          ),
          FilledButton(
            onPressed: busy || error != null || invalid.isNotEmpty
                ? null
                : () => intent(() {
                    widget.draft.apply();
                    Navigator.of(context).pop();
                  }),
            child: const LText('Apply'),
          ),
        ],
      );
    },
  );
}
