import '../../../script_studio/data/studio_ai.dart';

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../editor/application/editor_cubit.dart';
import '../../../scene_audio/presentation/audio_editor/scene_audio_cubit.dart';
import '../../../../core/media/application/waveform_cubit.dart';
import '../../../../core/document/domain/project.dart';
import '../../../../core/media/audio_playback.dart';
import '../../../../core/platform/file_picker_memory.dart';
import '../../../../l10n/app_strings.dart';
import '../../../scene_audio/presentation/audio_editor/widgets/audio_trim_editor.dart';
import '../../../segment_preview/presentation/preview_range/widgets/project_plan_preview.dart';
import '../../../output_variants/application/output_scene_snapshot.dart';
import '../../application/scene_sync_cubit.dart';
import '../../domain/sync_document.dart';
import 'widgets/scene_sync_cue_card.dart';
import '../../data/scene_linker.dart';
import '../../data/speech_engine.dart';

Future<void> showSceneSynchronization(
  BuildContext context, {
  required EditorCubit editor,
  required WaveformRepository waveforms,
  required FilePickerMemory picker,
}) async {
  final source = editor.state.project;
  final index = editor.state.sceneIndex;
  final ai = await createStudioAi();
  final speech = createSpeechTimingEngine();
  final audio = AudioPlayback();
  final draft = SceneSyncCubit(
    editor: editor,
    speech: speech,
    linker: CodexSceneSpeechLinker(ai),
    waveforms: waveforms,
    snapshot: () => OutputSceneSnapshot(editor.artworks).capture(source, index),
  );
  try {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          SceneSyncDialog(cubit: draft, audio: audio, picker: picker),
    );
  } finally {
    await draft.close();
    await audio.dispose();
    await speech.close();
    await ai.close();
  }
}

/// Public view accepts borrowed dependencies for native and widget QA.
class SceneSyncDialog extends StatefulWidget {
  const SceneSyncDialog({
    super.key,
    required this.cubit,
    required this.audio,
    required this.picker,
  });
  final SceneSyncCubit cubit;
  final AudioPlayback audio;
  final FilePickerMemory picker;
  @override
  State<SceneSyncDialog> createState() => _SceneSyncDialogState();
}

class _SceneSyncDialogState extends State<SceneSyncDialog> {
  late final script = TextEditingController(text: widget.cubit.state.script);
  bool reviewed = false;
  SyncSchedule? lastSchedule;
  String? inputError;
  @override
  void initState() {
    super.initState();
    widget.cubit.initialize();
  }

  @override
  void dispose() {
    script.dispose();
    super.dispose();
  }

  Future<void> addAudio() async {
    try {
      final files = await widget.picker.pickFiles(
        PickerLocation.audio,
        extensions: ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac'],
      );
      for (final f in files) {
        if (!mounted) return;
        await widget.cubit.addAudio(
          SceneAudioFile(f.name, f.readAsBytes, size: await f.length()),
        );
      }
    } catch (_) {
      if (mounted) setState(() => inputError = 'Unable to import audio.');
    }
  }

  Future<void> readScript() async {
    try {
      final file = await widget.picker.pickFile(
        PickerLocation.script,
        extensions: ['txt'],
      );
      if (file == null || !mounted) return;
      if (await file.length() > 64000) {
        throw const FormatException('Script is too large.');
      }
      final text = utf8.decode(await file.readAsBytes());
      if (!mounted) return;
      script.text = text;
      widget.cubit.setInput(script: text);
    } catch (_) {
      if (mounted) setState(() => inputError = 'Could not read the script.');
    }
  }

  Future<void> editAudio(SceneAudioClip clip) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const LText(AppString.editAudio),
        content: SizedBox(
          width: 600,
          height: MediaQuery.sizeOf(ctx).height * .65,
          child: AudioTrimEditor(
            source: clip,
            waveforms: widget.cubit.waveforms,
            onSave: (value) {
              widget.cubit.setClips([
                for (final c in widget.cubit.state.clips)
                  c.id == clip.id ? c.copyWith(clip: value) : c,
              ]);
              Navigator.pop(ctx);
            },
            onCancel: () => Navigator.pop(ctx),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<SceneSyncCubit, SceneSyncState>(
    bloc: widget.cubit,
    builder: (context, state) {
      if (!identical(lastSchedule, state.schedule)) {
        lastSchedule = state.schedule;
        reviewed = false;
      }
      final colors = Theme.of(context).colorScheme;
      final error = !state.inputValid
          ? 'Invalid synchronization input.'
          : state.error ?? inputError;
      final transcript = state.transcript;
      final cues = state.schedule?.cues ?? const <SyncCue>[];
      Widget preview() => state.busy || state.preview == null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (state.busy) const CircularProgressIndicator(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      (state.busy
                          ? context.localizeMessage(state.stage)
                          : context
                                .l10n
                                .analyzeNarrationPrepareEditablePreview),
                    ),
                  ),
                  if (state.busy &&
                      state.stage == 'Downloading the local speech model')
                    LinearProgressIndicator(value: state.progress),
                ],
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) => Center(
                child: SizedBox(
                  width: math.min(
                    constraints.maxWidth,
                    math.max(
                          0,
                          constraints.maxHeight - kMinInteractiveDimension,
                        ) *
                        widget.cubit.source.settings.size.aspectRatio,
                  ),
                  child: RepaintBoundary(
                    child: ProjectPlanPreview(
                      key: ValueKey(state.preview),
                      plan: state.preview!,
                      artworks: widget.cubit.editor.artworks,
                      audio: widget.audio,
                      initialFraction: 0,
                    ),
                  ),
                ),
              ),
            );
      Widget controls() => ListView(
        children: [
          Text(
            widget.cubit.sourceScene.name,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          const LText(
            AppString
                .narrationAnalyzedLocallySceneArtworkTextSentExistingScriptStudioConnectionSemantic,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: state.busy ? null : addAudio,
                  icon: const Icon(Icons.audio_file_outlined),
                  label: const LText(AppString.addNarration),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: state.busy ? null : readScript,
                tooltip: context.l10n.importScript,
                icon: const Icon(Icons.description_outlined),
              ),
            ],
          ),
          for (final clip in state.clips)
            ListTile(
              dense: true,
              title: Text(clip.clip.name),
              subtitle: Text(
                context.l10n.secondsAbbreviationValue(
                  clip.duration.toStringAsFixed(2),
                ),
              ),
              onTap: state.busy ? null : () => editAudio(clip),
              trailing: IconButton(
                tooltip: context.l10n.remove,
                onPressed: state.busy
                    ? null
                    : () => widget.cubit.setClips(
                        state.clips.where((c) => c.id != clip.id).toList(),
                      ),
                icon: const Icon(Icons.remove_circle_outline),
              ),
            ),
          TextField(
            controller: script,
            minLines: 3,
            maxLines: 6,
            maxLength: 16000,
            decoration: InputDecoration(
              labelText: context.l10n.narrationScriptOptional,
              helperText: context.l10n.recordingTimingAuthority,
            ),
            onChanged: (v) {
              reviewed = false;
              widget.cubit.setInput(script: v);
            },
          ),
          DropdownButtonFormField<String>(
            initialValue: state.language,
            decoration: InputDecoration(labelText: context.l10n.speechLanguage),
            items: [
              for (final value in ['auto', 'ar', 'en'])
                DropdownMenuItem(
                  value: value,
                  child: LText(switch (value) {
                    'ar' => AppString.arabicLanguage,
                    'en' => AppString.englishLanguage,
                    _ => AppString.detectAutomatically,
                  }),
                ),
            ],
            onChanged: (v) {
              if (v != null) widget.cubit.setInput(language: v);
            },
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: state.semanticOrder,
            onChanged: state.busy
                ? null
                : (v) => widget.cubit.setPolicy(semanticOrder: v),
            title: const LText(AppString.allowReviewedSemanticDrawingOrder),
            subtitle: const LText(
              AppString
                  .drawingOrderAlsoChangesLayerCompositingReviewOverlappingArtwork,
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: state.preserveExisting,
            onChanged: state.busy
                ? null
                : (v) => widget.cubit.setPolicy(preserveExisting: v),
            title: const LText(AppString.pinAllExistingElementTimings),
          ),
          if (!state.modelReady)
            OutlinedButton.icon(
              onPressed: state.busy ? null : widget.cubit.downloadModel,
              icon: const Icon(Icons.download),
              label: const LText(AppString.downloadLocalSpeechModel547Mb),
            ),
          FilledButton.icon(
            onPressed: state.busy || !state.modelReady
                ? null
                : widget.cubit.analyze,
            icon: const Icon(Icons.auto_awesome),
            label: const LText(AppString.analyzeSynchronize),
          ),
          if (state.busy)
            TextButton(
              onPressed: widget.cubit.cancel,
              child: const LText(AppString.cancelAnalysis),
            ),
          if (transcript != null)
            Text(
              context.l10n
                  .newPenAccentsExistingMarksRetainedHandAppearsDuringDrawingUsingProject(
                    '${state.schedule?.cues.where((c) => c.isEmphasis && c.emphasis != SyncEmphasis.none).length ?? 0}',
                  ),
            ),
          if (transcript != null)
            ExpansionTile(
              title: const LText(AppString.recognizedSpeechTiming),
              children: [
                SizedBox(
                  height: 180,
                  child: ListView.builder(
                    itemCount: transcript.words.length,
                    itemBuilder: (ctx, i) {
                      final w = transcript.words[i];
                      return ListTile(
                        dense: true,
                        title: Text('$i · ${w.text}'),
                        subtitle: Text(
                          '${w.start.toStringAsFixed(2)}–${w.end.toStringAsFixed(2)} s · ${(w.confidence * 100).round()}%',
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          if (cues.isNotEmpty) ...[
            const Divider(),
            const LText(
              AppString
                  .selectElementsResynchronizeOnlyPartEditedValuesPinnedAutomatically,
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: state.busy
                        ? null
                        : () => widget.cubit.resynchronize(),
                    child: const LText(AppString.resynchronizeScene),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: OutlinedButton(
                    onPressed: state.busy || state.selected.isEmpty
                        ? null
                        : () => widget.cubit.resynchronize(selectedOnly: true),
                    child: const LText(AppString.resynchronizeSelection),
                  ),
                ),
              ],
            ),
            for (final cue in cues)
              SceneSyncCueCard(
                key: ValueKey((transcript, cue.id)),
                cue: cue,
                name:
                    widget.cubit.sourceScene.graphics
                        .where((g) => g.id == cue.graphicId)
                        .firstOrNull
                        ?.name ??
                    '',
                transcript: transcript!,
                selected: state.selected.contains(cue.graphicId),
                busy: state.busy,
                onSelect: (v) => widget.cubit.select(cue.graphicId, v),
                onEdit: widget.cubit.editCue,
                onFieldValidity: widget.cubit.setFieldValidity,
                onLink: (first, last) => widget.cubit.editWord(
                  cue.graphicId,
                  first: first,
                  last: last,
                ),
              ),
          ],
        ],
      );
      return AlertDialog(
        title: const LText(AppString.synchronizeSceneNarration),
        content: SizedBox(
          width: 1260,
          height: MediaQuery.sizeOf(context).height * .78,
          child: Column(
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    context.localizeMessage(error),
                    style: TextStyle(color: colors.error),
                  ),
                ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => constraints.maxWidth >= 900
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(flex: 3, child: Center(child: preview())),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: controls()),
                          ],
                        )
                      : DefaultTabController(
                          length: 2,
                          child: Column(
                            children: [
                              const TabBar(
                                tabs: [
                                  Tab(child: LText(AppString.preview)),
                                  Tab(child: LText(AppString.timing)),
                                ],
                              ),
                              Expanded(
                                child: TabBarView(
                                  children: [preview(), controls()],
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
              if (state.schedule?.issues.isNotEmpty == true)
                SizedBox(
                  height: 92,
                  child: ListView(
                    children: [
                      for (final issue in state.schedule!.issues)
                        Text(
                          '${issue.blocking ? '⚠' : '•'} ${context.localizeMessage(issue.message)}${issue.cueId == null ? '' : ' · ${widget.cubit.sourceScene.graphics.where((g) => g.id == issue.cueId).firstOrNull?.name ?? issue.cueId}'}',
                          style: TextStyle(
                            color: issue.blocking
                                ? colors.error
                                : colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: reviewed,
                onChanged: state.canApply
                    ? (v) => setState(() => reviewed = v ?? false)
                    : null,
                title: const LText(
                  AppString.iReviewedNarrationTimingEmphasisPreview,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const LText(AppString.cancel),
          ),
          FilledButton(
            onPressed: reviewed && state.canApply
                ? () {
                    if (widget.cubit.apply()) {
                      Navigator.pop(context);
                    } else {
                      setState(
                        () => inputError = 'The scene changed. Reopen synchronization to review the current scene.',
                      );
                    }
                  }
                : null,
            child: const LText(AppString.apply),
          ),
        ],
      );
    },
  );
}
