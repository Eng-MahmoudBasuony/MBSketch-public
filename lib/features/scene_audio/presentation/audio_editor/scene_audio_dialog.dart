import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'scene_audio_cubit.dart';
import '../../../editor/application/editor_cubit.dart';
import '../../../../core/media/application/waveform_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../l10n/app_strings.dart';
import '../../../design_system/presentation/fields/numeric_field.dart';
import 'widgets/audio_settings_content.dart';
import 'widgets/audio_trim_editor.dart';

Future<void> showSceneAudioDialog(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
  required FilePickerMemory picker,
  required double sceneDuration,
  String? initialClipId,
  bool pickWhenEmpty = false,
}) async {
  final cubit = SceneAudioCubit(editor, waveforms);
  try {
    await showDialog<void>(
      context: context,
      builder: (_) => _SceneAudioDialog(
        cubit: cubit,
        picker: picker,
        sceneDuration: sceneDuration,
        initialClipId: initialClipId,
        pickWhenEmpty: pickWhenEmpty,
      ),
    );
  } finally {
    await cubit.close();
  }
}

class _SceneAudioDialog extends StatefulWidget {
  const _SceneAudioDialog({
    required this.cubit,
    required this.picker,
    required this.sceneDuration,
    this.initialClipId,
    required this.pickWhenEmpty,
  });
  final SceneAudioCubit cubit;
  final FilePickerMemory picker;
  final double sceneDuration;
  final String? initialClipId;
  final bool pickWhenEmpty;
  @override
  State<_SceneAudioDialog> createState() => _SceneAudioDialogState();
}

class _SceneAudioDialogState extends State<_SceneAudioDialog> {
  String? selected, applyError, editing;
  bool extendHold = false;
  final scroll = ScrollController();

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void remove(SceneAudioClip clip) {
    if (widget.cubit.state.busy) return;
    final index = widget.cubit.state.clips.indexOf(clip);
    widget.cubit.remove(clip.id);
    final remaining = widget.cubit.state.clips;
    setState(() {
      selected = remaining.isEmpty
          ? null
          : remaining[index.clamp(0, remaining.length - 1)].id;
      applyError = null;
    });
  }

  @override
  void initState() {
    super.initState();
    selected = widget.cubit.state.clips.any((c) => c.id == widget.initialClipId)
        ? widget.initialClipId
        : widget.cubit.state.clips.firstOrNull?.id;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await widget.cubit.prepare();
      if (mounted && widget.pickWhenEmpty && widget.cubit.state.clips.isEmpty) {
        await add();
      }
    });
  }

  Future<void> add() async {
    try {
      final files = await widget.picker.pickFiles(
        PickerLocation.audio,
        extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
      );
      if (!mounted) return;
      await widget.cubit.add([
        for (final f in files)
          SceneAudioFile(f.name, f.readAsBytes, size: await f.length()),
      ]);
      if (mounted && selected == null) {
        setState(() => selected = widget.cubit.state.clips.firstOrNull?.id);
      }
    } catch (_) {
      if (mounted) setState(() => applyError = 'Unable to import audio.');
    }
  }

  Future<void> replace(SceneAudioClip clip) async {
    try {
      final file = await widget.picker.pickFile(
        PickerLocation.audio,
        extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg'],
      );
      if (!mounted || file == null) return;
      await widget.cubit.replace(
        clip.id,
        SceneAudioFile(file.name, file.readAsBytes, size: await file.length()),
      );
      if (mounted) setState(() => selected = clip.id);
    } catch (_) {
      if (mounted) setState(() => applyError = 'Unable to import audio.');
    }
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocConsumer<SceneAudioCubit, SceneAudioState>(
    bloc: widget.cubit,
    listener: (_, _) => setState(() => applyError = null),
    builder: (context, state) {
      final clip = state.clips.where((c) => c.id == selected).firstOrNull;
      final exceedsScene = state.exceedsScene(widget.sceneDuration);
      final error = state.error ?? applyError;
      final trim = state.clips.where((c) => c.id == editing).firstOrNull;
      if (trim != null) {
        return AlertDialog(
          title: const LText('Edit audio'),
          content: SizedBox(
            width: 640,
            height: MediaQuery.sizeOf(context).height * .65,
            child: AudioTrimEditor(
              key: ValueKey(trim.id),
              source: trim,
              waveforms: widget.cubit.waveforms,
              onCancel: () => setState(() => editing = null),
              onSave: (audio) {
                widget.cubit.edit(trim.id, audio, trim.start);
                setState(() => editing = null);
              },
            ),
          ),
        );
      }
      return AlertDialog(
        title: const LText('Scene audio clips'),
        content: SizedBox(
          width: 640,
          child: Scrollbar(
            controller: scroll,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: scroll,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LText(
                    'Add recordings, review their order, then apply once. Changes remain a draft until applied.',
                  ),
                  Text(
                    context.tr('Up to {count} clips and {size} MB per scene.', {
                      'count': maxSceneAudioClips,
                      'size': maxSceneAudioBytes ~/ (1024 * 1024),
                    }),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  SwitchListTile.adaptive(
                    title: const LText('Arrange clips consecutively'),
                    value: state.sequential,
                    onChanged: state.busy ? null : widget.cubit.setSequential,
                  ),
                  TextButton.icon(
                    onPressed: state.busy ? null : add,
                    icon: const Icon(Icons.add),
                    label: const LText('Add audio clips'),
                  ),
                  if (state.clips.isEmpty && !state.busy)
                    const LText(
                      'Choose one or more recordings to add to this scene.',
                    ),
                  if (state.busy) const LinearProgressIndicator(),
                  ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: state.clips.length,
                    onReorderItem: widget.cubit.reorder,
                    itemBuilder: (context, i) {
                      final c = state.clips[i];
                      return ListTile(
                        key: ValueKey(c.id),
                        selected: c.id == selected,
                        leading: ReorderableDragStartListener(
                          index: i,
                          enabled: !state.busy,
                          child: Icon(
                            Icons.drag_handle,
                            semanticLabel: context.tr('Reorder audio clips'),
                          ),
                        ),
                        title: Text(c.clip.name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: context.tr('Edit audio'),
                              icon: const Icon(Icons.content_cut),
                              onPressed: state.busy || c.sourceDuration <= 0
                                  ? null
                                  : () => setState(() {
                                      selected = c.id;
                                      editing = c.id;
                                    }),
                            ),
                            IconButton(
                              tooltip: context.tr('Replace audio'),
                              icon: const Icon(Icons.swap_horiz),
                              onPressed: state.busy ? null : () => replace(c),
                            ),
                            IconButton(
                              tooltip: context.tr('Remove audio'),
                              icon: Icon(
                                Icons.delete_outline,
                                color: Theme.of(context).colorScheme.error,
                              ),
                              onPressed: state.busy ? null : () => remove(c),
                            ),
                          ],
                        ),
                        subtitle: Text(
                          context.tr(
                            'Starts at {start}s · duration {duration}s',
                            {
                              'start': c.start.toStringAsFixed(2),
                              'duration': c.duration.toStringAsFixed(2),
                            },
                          ),
                        ),
                        onTap: state.busy
                            ? null
                            : () => setState(() => selected = c.id),
                      );
                    },
                  ),
                  if (clip != null) ...[
                    if (!state.sequential)
                      NumericField(
                        label: 'Start in scene (seconds)',
                        value: clip.start,
                        onChanged: (v) =>
                            widget.cubit.edit(clip.id, clip.clip, v),
                      ),
                    AbsorbPointer(
                      absorbing: state.busy,
                      child: AudioSettingsContent(
                        key: ValueKey(clip.id),
                        scrollable: false,
                        name: clip.clip.name,
                        start: clip.clip.trimStart,
                        end: clip.clip.trimEnd,
                        volume: clip.clip.volume,
                        onStart: (v) => edit(clip, start: v),
                        onEnd: (v) => edit(clip, end: v),
                        onVolume: (v) => edit(clip, volume: v),
                        onRemove: () => remove(clip),
                      ),
                    ),
                  ],
                  if (state.failed.isNotEmpty)
                    Text(
                      context.tr('Audio import failed: {files}', {
                        'files': state.failed.join(', '),
                      }),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          SizedBox(
            width: 640,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (exceedsScene || extendHold)
                  CheckboxListTile(
                    title: const LText('Extend the scene hold to fit audio'),
                    value: extendHold,
                    onChanged: state.busy
                        ? null
                        : (v) => setState(() {
                            extendHold = v ?? false;
                            applyError = null;
                          }),
                  ),
                if (error != null || (exceedsScene && !extendHold))
                  SizedBox(
                    width: 640,
                    child: Text(
                      context.tr(
                        error ?? 'Audio exceeds the scene. Extend the scene hold or adjust timing.',
                      ),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: 8,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const LText('Cancel'),
                    ),
                    FilledButton(
                      onPressed: state.busy || state.error != null
                          ? null
                          : () {
                              final error = widget.cubit.apply(
                                sceneDuration: widget.sceneDuration,
                                extendHold: extendHold,
                              );
                              if (error == null) {
                                Navigator.pop(context);
                              } else {
                                setState(() => applyError = error);
                              }
                            },
                      child: const LText('Apply'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
  void edit(SceneAudioClip c, {double? start, double? end, double? volume}) {
    if (widget.cubit.state.busy) return;
    setState(() => applyError = null);
    widget.cubit.edit(
      c.id,
      AudioClip(
        name: c.clip.name,
        data: c.clip.data,
        beforeLeveling: c.clip.beforeLeveling,
        trimStart: start ?? c.clip.trimStart,
        trimEnd: end ?? c.clip.trimEnd,
        volume: volume ?? c.clip.volume,
        drawingOnly: c.clip.drawingOnly,
      ),
      c.start,
    );
  }
}
